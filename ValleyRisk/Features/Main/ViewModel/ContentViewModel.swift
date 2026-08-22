//
//  ContentViewModel.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation
import Combine

@MainActor
final class ContentViewModel: ObservableObject {
    /// 물놀이관리지역을 받아 올 시도입니다.
    static let targetSidoName = "경상북도"

    private let networkClient: NetworkClient
    /// 물놀이관리지역은 정적 자료이자 호출 수가 가장 많은 조회라 캐시를 끼웁니다.
    private let waterPlayCache: WaterPlayAreaCache
    private let geminiRiskChatService: GeminiRiskChatService
    private var firstLoadedValley: TourAPIValleyResponseDTO.Valley?
    @Published private(set) var riskSnapshots: [RiskSnapshot] = []
    @Published private(set) var isLoadingValleys = false
    @Published private(set) var valleyLoadErrorMessage: String?
    @Published private(set) var dashboardSummary: DashboardSummaryDisplay?
    @Published private(set) var riskValleyCards: [RiskValleyCardDisplay] = []
    @Published private(set) var searchItems: [ValleyListItemDisplay] = []
    @Published private(set) var searchRegions: [String] = []
    @Published private(set) var searchDetails: [String: ValleyDetailDisplay] = [:]
    @Published private(set) var isLoadingSummary = false

    /// TourAPI 원본 캐시입니다. 계곡 목록 경로와 요약 경로가 같은 집합을 공유합니다.
    private var cachedValleys: [TourAPIValleyResponseDTO.Valley]?
    /// 계곡 이름별 주소·사진(TourAPI 원본)입니다. 카드 매핑에 씁니다.
    private var valleyDetailByName: [String: DashboardValleyDetail] = [:]
    /// 수위관측소 제원 캐시입니다. 60분 요약과 하루 요약이 같은 목록을 씁니다.
    private var cachedWaterLevelStations: [WaterLevelStationDTO]?
    /// 인명구조함·위험표지판 번들 데이터입니다. 한 번만 로드합니다.
    private lazy var rescueFacilityStore = RescueFacilityStore.loadFromBundle()
    /// 소방서·119안전센터 좌표 번들 데이터입니다. "인근 구조 인력"에 씁니다.
    private lazy var fireStationStore = RescueFacilityStore.loadFromBundle(resource: "FireStations")
    /// 구조 인력(안전센터)은 출동 거리를 고려해 구조함보다 넓은 반경을 씁니다. 단위는 km입니다.
    private static let rescuerRadiusKilometers: Double = 10

    /// 홈 카드를 "내 근처" 순으로 정렬하기 위한 현재 위치 공급자입니다.
    private let locationProvider: LocationProvider
    private var locationCancellable: AnyCancellable?
    /// 위치가 요약보다 늦게 도착하면 API 재호출 없이 카드만 다시 매핑하기 위한 입력 보관입니다.
    private var lastCardInputs: CardMappingInputs?

    private struct CardMappingInputs {
        let valleys: [ValleyPoint]
        let samples: [WeatherGridSample]
        let water: RegionWaterLevelSummary?
        let rain: RegionRainfallSummary?
        let depth: RegionWaterPlaySummary?
        let floodStatuses: [String: FloodForecastStatus]?
    }

    init(
        networkClient: NetworkClient? = nil,
        geminiRiskChatService: GeminiRiskChatService? = nil,
        waterPlayCache: WaterPlayAreaCache = WaterPlayAreaCache(sidoName: ContentViewModel.targetSidoName),
        locationProvider: LocationProvider? = nil
    ) {
        let networkClient = networkClient ?? NetworkClient()
        self.networkClient = networkClient
        self.geminiRiskChatService = geminiRiskChatService
            ?? GeminiRiskChatService(networkClient: networkClient)
        self.waterPlayCache = waterPlayCache
        self.locationProvider = locationProvider ?? LocationProvider()

        // 위치가 늦게 도착하면 이미 받아 둔 요약으로 카드만 다시 정렬합니다.
        locationCancellable = self.locationProvider.$coordinate
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] coordinate in
                self?.remapRiskCards(userLocation: coordinate)
            }

        // 직전 실행의 데이터를 즉시 보여줍니다(stale-while-revalidate). 최초 설치에만 스켈레톤이 뜹니다.
        if let snapshot = DashboardSnapshotStore.load() {
            dashboardSummary = snapshot.summary
            riskValleyCards = snapshot.riskValleyCards
            searchItems = snapshot.searchItems
            searchRegions = snapshot.searchRegions
            searchDetails = snapshot.searchDetails
        }
    }

    /// 향후 챗봇 화면에서 계산이 끝난 스냅샷과 질문을 전달하는 진입점입니다.
    @discardableResult
    func askGemini(
        question: String,
        snapshot: RiskSnapshot,
        conversationHistory: [GeminiConversationTurn] = []
    ) async throws -> GeminiRiskReply {
        try await geminiRiskChatService.ask(
            question: question,
            snapshot: snapshot,
            conversationHistory: conversationHistory
        )
    }

    /// 홈의 Gemini 버튼을 직접 눌렀을 때만 API를 한 번 호출합니다.
    ///
    /// 아직 계산식 통합 전이므로 TourAPI에서 받은 계곡 식별 정보만 사실로 넣고,
    /// 기상·수문·위험 정보는 명시적으로 `unavailable`로 전달합니다.
    func runGeminiConnectionTest() async {
        guard let valley = firstLoadedValley else {
            print("[Gemini 버튼 테스트] 계곡 목록이 준비되지 않아 호출하지 않았습니다. 잠시 후 다시 눌러 주세요.")
            return
        }

        guard let snapshot = makeGeminiConnectionTestSnapshot(for: valley) else {
            print("[Gemini 버튼 테스트] 계곡 식별 정보가 불완전해 호출하지 않았습니다.")
            return
        }

        print("\n========== Gemini 버튼 테스트 ==========")
        print("버튼을 눌러 1회 호출합니다.")
        print("모델: \(GeminiEndpoint.model)")
        print("기준 계곡: \(snapshot.valley.name)")
        print("스냅샷 ID: \(snapshot.snapshotID)")

        do {
            let reply = try await askGemini(
                question: "Gemini API 연결 테스트입니다. RISK_SNAPSHOT에서 확인 가능한 정보와 확인할 수 없는 정보를 구분해 안내해 주세요.",
                snapshot: snapshot
            )

            print("응답: \(reply.answer.answerKo)")
            print("사용 영역: \(reply.answer.usedFactSections.map(\.rawValue).joined(separator: ", "))")
            print("데이터 불충분: \(reply.answer.insufficientData)")
            print("Interaction ID: \(reply.interactionID ?? "미저장(store=false)")")
        } catch let networkError as NetworkError {
            print("[Gemini 버튼 테스트 실패] \(maskCredentials(networkError.log()))")
        } catch let chatError as GeminiRiskChatError {
            switch chatError {
            case .interactionNotCompleted(let status, let message):
                print("[Gemini 버튼 테스트 실패] status=\(status)")
                if let message, !message.isEmpty {
                    print("Gemini 오류: \(maskCredentials(message))")
                }
            case .missingOutput:
                print("[Gemini 버튼 테스트 실패] model_output 텍스트가 없습니다.")
            case .invalidStructuredOutput(let output):
                print("[Gemini 버튼 테스트 실패] 구조화 응답 디코딩에 실패했습니다.")
                print("응답 미리보기: \(String(output.prefix(500)))")
            case .snapshotMismatch(let expected, let received):
                print("[Gemini 버튼 테스트 실패] 스냅샷 불일치 expected=\(expected), received=\(received)")
            case .emptyQuestion:
                print("[Gemini 버튼 테스트 실패] 질문이 비어 있습니다.")
            }
        } catch {
            print("[Gemini 버튼 테스트 실패] \(maskCredentials(error.localizedDescription))")
        }

        print("=======================================")
    }

    func fetchGyeongbukValleys() async {
        guard !isLoadingValleys else { return }
        isLoadingValleys = true
        valleyLoadErrorMessage = nil
        defer { isLoadingValleys = false }

        do {
            let endpoint = try TourAPIEndpoint.valleys(numOfRows: 200)
            let request = try endpoint.makeURLrequest()
            let dto: TourAPIValleyResponseDTO = try await networkClient.request(for: request)
            let valleys = dto.response.body.items?.item ?? []
            cachedValleys = valleys

            riskSnapshots = valleys.compactMap { makeUnavailableRiskSnapshot(for: $0) }

            firstLoadedValley = valleys.first {
                $0.contentId != nil
                    && $0.title != nil
                    && $0.latitude != nil
                    && $0.longitude != nil
            }

            printValleys(valleys, totalCount: dto.response.body.totalCount)

            if let valley = valleys.first {
                await printWeatherSources(for: valley)
                await printHydrologySources(for: valley)
            }
        } catch let networkError as NetworkError {
            valleyLoadErrorMessage = "계곡 목록을 불러오지 못했습니다."
            print("[TourAPI] 경상북도 계곡 조회 실패: \(networkError.log())")
        } catch {
            valleyLoadErrorMessage = "계곡 목록을 불러오지 못했습니다."
            print("[TourAPI] 경상북도 계곡 조회 실패: \(error.localizedDescription)")
        }
    }

    private func printValleys(
        _ valleys: [TourAPIValleyResponseDTO.Valley],
        totalCount: Int
    ) {
        print("========== 경상북도 계곡 목록 ==========")
        print("전체 결과: \(totalCount)개 / 현재 페이지: \(valleys.count)개")

        for (index, valley) in valleys.enumerated() {
            let title = valley.title ?? "이름 없음"
            let address = valley.address ?? "주소 없음"
            let latitude = valley.latitude.map { String($0) } ?? "위도 없음"
            let longitude = valley.longitude.map { String($0) } ?? "경도 없음"

            print(
                """

                [\(index + 1)] \(title)
                주소: \(address)
                위도: \(latitude)
                경도: \(longitude)
                콘텐츠 ID: \(valley.contentId ?? "없음")
                """
            )
        }

        print("======================================")
    }

    private func printWeatherSources(for valley: TourAPIValleyResponseDTO.Valley) async {
        guard
            let latitude = valley.latitude,
            let longitude = valley.longitude
        else {
            print("[기상 API] 기준 계곡의 위도·경도가 없어 조회를 건너뜁니다.")
            return
        }

        print("\n========== 기상 API 연동 확인 ==========")
        print("기준 계곡: \(valley.title ?? "이름 없음")")
        print("좌표: \(latitude), \(longitude)")

        guard let grid = await fetchKMAHubGrid(
            latitude: latitude,
            longitude: longitude
        ) else {
            print("기상 격자를 확인하지 못해 지점별 기상 조회를 중단합니다.")
            print("======================================")
            return
        }

        print("기상 격자: nx=\(grid.gridX), ny=\(grid.gridY)")

        await printForecastPortalData(gridX: grid.gridX, gridY: grid.gridY)
        await printTenMinuteHubData(gridX: grid.gridX, gridY: grid.gridY)
        await printRadarMetadata()
        print("======================================")
    }

    private func fetchKMAHubGrid(
        latitude: Double,
        longitude: Double
    ) async -> KMAHubGridCoordinateDTO? {
        do {
            let endpoint = try KMAAPIHubEndpoint.gridCoordinate(
                latitude: latitude,
                longitude: longitude
            )
            let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
            return try KMAHubGridCoordinateDTO(text: text)
        } catch let networkError as NetworkError {
            print("[APIHub 좌표변환] 조회 실패: \(networkError.log())")
            return nil
        } catch {
            print("[APIHub 좌표변환] 조회 실패: \(error.localizedDescription)")
            return nil
        }
    }

    private func printForecastPortalData(gridX: Int, gridY: Int) async {
        do {
            let observationEndpoint = try KMAForecastEndpoint.ultraShortObservation(
                baseTime: .latestUltraShortObservation(),
                gridX: gridX,
                gridY: gridY
            )
            let observationDTO: KMAForecastResponseDTO = try await networkClient.request(
                for: observationEndpoint.makeURLrequest()
            )

            print("\n[공공데이터포털 초단기실황]")
            printForecastItems(
                observationDTO.response.body?.items.item ?? [],
                categories: ["PTY", "RN1", "T1H", "WSD", "REH"]
            )
        } catch {
            print("[공공데이터포털 초단기실황] 조회 실패: \(error.localizedDescription)")
        }

        do {
            let forecastEndpoint = try KMAForecastEndpoint.ultraShortForecast(
                baseTime: .latestUltraShortForecast(),
                gridX: gridX,
                gridY: gridY
            )
            let forecastDTO: KMAForecastResponseDTO = try await networkClient.request(
                for: forecastEndpoint.makeURLrequest()
            )

            print("\n[공공데이터포털 초단기예보]")
            printForecastItems(
                forecastDTO.response.body?.items.item ?? [],
                categories: ["PTY", "RN1", "T1H", "WSD", "REH", "POP"]
            )
        } catch {
            print("[공공데이터포털 초단기예보] 조회 실패: \(error.localizedDescription)")
        }
    }

    private func printForecastItems(
        _ items: [KMAForecastResponseDTO.Item],
        categories: Set<String>
    ) {
        let filteredItems = items.filter { categories.contains($0.category) }

        guard !filteredItems.isEmpty else {
            print("필요 기상 요소 없음")
            return
        }

        for item in filteredItems {
            let forecastTimestamp = [item.forecastDate, item.forecastTime]
                .compactMap { $0 }
                .joined(separator: " ")
            let timestamp = forecastTimestamp.isEmpty
                ? "\(item.baseDate) \(item.baseTime)"
                : forecastTimestamp
            print("\(timestamp) | \(item.category)=\(item.value ?? "값 없음")")
        }
    }

    private func printTenMinuteHubData(gridX: Int, gridY: Int) async {
        let issueTime = KMARequestTime.latestTenMinuteGrid()
        let effectiveTime = KMARequestTime.nextHourlyForecast()
        let observationVariables = KMAAPIHubEndpoint.WeatherVariable.allCases.filter {
            $0 != .precipitationProbability
        }

        print("\n[기상청 APIHub 10분 실황 | \(issueTime.dateTime)]")
        for variable in observationVariables {
            do {
                let endpoint = try KMAAPIHubEndpoint.tenMinuteObservation(
                    issueTime: issueTime,
                    variable: variable
                )
                let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
                do {
                    let dto = try KMAHubASCIIGridDTO(text: text)
                    let value = dto.value(gridX: gridX, gridY: gridY)
                    print("\(variable.rawValue)=\(value.map { String($0) } ?? "값 없음")")
                } catch {
                    print("\(variable.rawValue)=파싱 실패 | 응답: \(responsePreview(text))")
                }
            } catch let networkError as NetworkError {
                print("\(variable.rawValue)=조회 실패(\(networkError.log()))")
            } catch {
                print("\(variable.rawValue)=조회 실패(\(error.localizedDescription))")
            }
        }

        print("\n[기상청 APIHub 10분 초단기예보 | \(effectiveTime.hourlyDateTime)]")
        for variable in KMAAPIHubEndpoint.WeatherVariable.allCases {
            do {
                let endpoint = try KMAAPIHubEndpoint.tenMinuteForecast(
                    issueTime: issueTime,
                    effectiveTime: effectiveTime,
                    variable: variable
                )
                let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
                do {
                    let dto = try KMAHubASCIIGridDTO(text: text)
                    let value = dto.value(gridX: gridX, gridY: gridY)
                    print("\(variable.rawValue)=\(value.map { String($0) } ?? "값 없음")")
                } catch {
                    print("\(variable.rawValue)=파싱 실패 | 응답: \(responsePreview(text))")
                }
            } catch let networkError as NetworkError {
                print("\(variable.rawValue)=조회 실패(\(networkError.log()))")
            } catch {
                print("\(variable.rawValue)=조회 실패(\(error.localizedDescription))")
            }
        }
    }

    private func printRadarMetadata() async {
        let observationTime = KMARequestTime.latestRadar()

        for product in KMAAPIHubEndpoint.RadarProduct.allCases {
            do {
                let endpoint = try KMAAPIHubEndpoint.radarMetadata(
                    product: product,
                    observationTime: observationTime
                )
                let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
                let dto = KMARadarMetadataDTO(text: text)

                print("\n[기상청 APIHub 레이더 \(product.rawValue)]")
                print("요청 기준시각: \(observationTime.dateTime)")
                print("관측시각: \(dto.observedAt ?? "확인 불가")")
                print("생성시각: \(dto.generatedAt ?? "확인 불가")")
                print(
                    "격자: \(dto.xCount.map(String.init) ?? "확인 불가") x " +
                    "\(dto.yCount.map(String.init) ?? "확인 불가")"
                )
                print("수평 해상도: \(dto.horizontalResolutionMeters.map { "\($0)m" } ?? "확인 불가")")

                let stationCount = dto.stationCount ?? dto.stationCodes.count
                let stationList = dto.stationCodes.isEmpty
                    ? "확인 불가"
                    : dto.stationCodes.joined(separator: ", ")
                print("사용 관측소: \(stationCount)개 [\(stationList)]")
            } catch let networkError as NetworkError {
                print("[기상청 APIHub 레이더 \(product.rawValue)] 조회 실패: \(networkError.log())")
            } catch {
                print("[기상청 APIHub 레이더 \(product.rawValue)] 조회 실패: \(error.localizedDescription)")
            }
        }
    }

    private func printGyeongbukWarnings() async {
        do {
            let endpoint = try KMAAPIHubEndpoint.weatherWarnings()
            let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
            let dto = KMAWeatherWarningDTO(text: text)

            print("\n[기상청 APIHub 경상북도 기상특보]")
            if dto.gyeongbukWarnings.isEmpty {
                print("현재 발효 중인 경상북도 특보 없음")
            } else {
                for warning in dto.gyeongbukWarnings {
                    print(
                        "\(warning.regionName) | 종류=\(warning.warningType) " +
                        "수준=\(warning.level) 명령=\(warning.command) " +
                        "발효=\(warning.effectiveAt)"
                    )
                }
            }
        } catch let networkError as NetworkError {
            print("[기상청 APIHub 경상북도 기상특보] 조회 실패: \(networkError.log())")
        } catch {
            print("[기상청 APIHub 경상북도 기상특보] 조회 실패: \(error.localizedDescription)")
        }
    }

    // MARK: - 수문 자료 (한강홍수통제소 표준수문DB)

    private func printHydrologySources(for valley: TourAPIValleyResponseDTO.Valley) async {
        guard
            let latitude = valley.latitude,
            let longitude = valley.longitude
        else {
            print("[수문 API] 기준 계곡의 위도·경도가 없어 조회를 건너뜁니다.")
            return
        }

        let coordinate = GeoCoordinate(latitude: latitude, longitude: longitude)

        print("\n========== 수문 API 연동 확인 ==========")
        print("기준 계곡: \(valley.title ?? "이름 없음")")

        await printNearestWaterLevel(for: coordinate)
        await printNearestRainfall(for: coordinate)
        await printFloodForecasts()
        print("======================================")
    }

    private func printNearestWaterLevel(for coordinate: GeoCoordinate) async {
        do {
            let stations: [WaterLevelStationDTO] = try await fetchHydrology(
                HydrologyEndpoint.stationList(.waterLevel)
            )
            let gyeongbukStations = stations.filter(\.isGyeongbuk)

            print("\n[한강홍수통제소 10분 수위]")
            print("경상북도 수위관측소: \(gyeongbukStations.count)개")

            guard let match = NearestStationFinder.nearest(
                to: coordinate,
                in: gyeongbukStations
            ) else {
                print("반경 \(Int(NearestStationFinder.defaultMaximumDistance))km 안에 수위관측소가 없습니다.")
                return
            }

            let station = match.station
            print("최근접 관측소: \(station.name ?? station.code) (\(String(format: "%.1f", match.distance))km)")

            let observations: [WaterLevelObservationDTO] = try await fetchHydrology(
                HydrologyEndpoint.observations(
                    .waterLevel,
                    stationCode: station.code,
                    from: .latestTenMinuteGrid(delayMinutes: 80),
                    to: .latestTenMinuteGrid()
                )
            )

            guard let latest = observations.first else {
                print("최근 수위 자료가 없습니다.")
                return
            }

            print("관측시각: \(latest.observedAt)")
            print("수위: \(latest.waterLevel.map { "\($0)m" } ?? "값 없음")")
            print("유량: \(latest.flowRate.map { "\($0)㎥/s" } ?? "값 없음")")

            // 응답은 최신순이므로 마지막 항목이 한 시간 전 값입니다.
            if let oldest = observations.last,
               let latestLevel = latest.waterLevel,
               let oldestLevel = oldest.waterLevel,
               observations.count > 1 {
                let change = latestLevel - oldestLevel
                print("최근 \(observations.count)개 구간 수위 변화: \(String(format: "%+.2f", change))m")
            }

            if station.hasWarningLevels {
                let levels = [
                    ("주의", station.attentionLevel),
                    ("경계", station.warningLevel),
                    ("경보", station.alertLevel),
                    ("심각", station.seriousLevel)
                ]
                .compactMap { name, level in level.map { "\(name) \($0)m" } }
                .joined(separator: " | ")

                print("기준수위: \(levels)")
            } else {
                print("기준수위: 미설정 관측소")
            }
        } catch let networkError as NetworkError {
            print("[한강홍수통제소 10분 수위] 조회 실패: \(maskCredentials(networkError.log()))")
        } catch {
            print("[한강홍수통제소 10분 수위] 조회 실패: \(maskCredentials("\(error)"))")
        }
    }

    private func printNearestRainfall(for coordinate: GeoCoordinate) async {
        do {
            let stations: [RainfallStationDTO] = try await fetchHydrology(
                HydrologyEndpoint.stationList(.rainfall)
            )
            let gyeongbukStations = stations.filter(\.isGyeongbuk)

            print("\n[한강홍수통제소 10분 우량]")
            print("경상북도 우량관측소: \(gyeongbukStations.count)개")

            guard let match = NearestStationFinder.nearest(
                to: coordinate,
                in: gyeongbukStations
            ) else {
                print("반경 \(Int(NearestStationFinder.defaultMaximumDistance))km 안에 우량관측소가 없습니다.")
                return
            }

            let station = match.station
            print("최근접 관측소: \(station.name ?? station.code) (\(String(format: "%.1f", match.distance))km)")

            let observations: [RainfallObservationDTO] = try await fetchHydrology(
                HydrologyEndpoint.observations(
                    .rainfall,
                    stationCode: station.code,
                    from: .latestTenMinuteGrid(delayMinutes: 80),
                    to: .latestTenMinuteGrid()
                )
            )

            guard let latest = observations.first else {
                print("최근 강수량 자료가 없습니다.")
                return
            }

            print("관측시각: \(latest.observedAt)")
            print("10분 강수량: \(latest.rainfall.map { "\($0)mm" } ?? "값 없음")")

            // 값이 하나도 없는 관측소가 있어 누적 0mm와 미관측을 구분해야 합니다.
            let measuredRainfall = observations.compactMap(\.rainfall)
            if measuredRainfall.isEmpty {
                print("최근 \(observations.count)개 구간 누적 강수량: 값 없음 (미관측 관측소)")
            } else {
                let accumulated = measuredRainfall.reduce(0, +)
                print(
                    "최근 \(observations.count)개 구간 누적 강수량: " +
                    "\(String(format: "%.1f", accumulated))mm (\(measuredRainfall.count)개 구간 관측)"
                )
            }
        } catch let networkError as NetworkError {
            print("[한강홍수통제소 10분 우량] 조회 실패: \(maskCredentials(networkError.log()))")
        } catch {
            print("[한강홍수통제소 10분 우량] 조회 실패: \(maskCredentials("\(error)"))")
        }
    }

    private func printFloodForecasts() async {
        do {
            let forecasts: [FloodForecastDTO] = try await fetchHydrology(
                HydrologyEndpoint.floodForecasts()
            )

            print("\n[한강홍수통제소 홍수예보발령]")
            if forecasts.isEmpty {
                print("현재 발령 중인 홍수예보 없음")
            } else {
                for forecast in forecasts {
                    print(forecast.summary)
                }
            }
        } catch let networkError as NetworkError {
            print("[한강홍수통제소 홍수예보발령] 조회 실패: \(maskCredentials(networkError.log()))")
        } catch {
            print("[한강홍수통제소 홍수예보발령] 조회 실패: \(maskCredentials("\(error)"))")
        }
    }

    private func fetchHydrology<Content: Decodable>(
        _ endpoint: HydrologyEndpoint
    ) async throws -> [Content] {
        let dto: HydrologyResponseDTO<Content> = try await networkClient.request(
            for: endpoint.makeURLrequest()
        )
        return try dto.items
    }

    private func responsePreview(_ text: String) -> String {
        let preview = maskCredentials(
            text
                .replacingOccurrences(of: "\r", with: " ")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        )

        return String(preview.prefix(200))
    }

    private func makeGeminiConnectionTestSnapshot(
        for valley: TourAPIValleyResponseDTO.Valley
    ) -> RiskSnapshot? {
        makeUnavailableRiskSnapshot(for: valley)
    }

    /// 계산 파이프라인 결합 전에는 TourAPI의 계곡 식별 정보만 사용하고,
    /// 나머지 영역을 명시적으로 `unavailable`로 둡니다.
    private func makeUnavailableRiskSnapshot(
        for valley: TourAPIValleyResponseDTO.Valley
    ) -> RiskSnapshot? {
        guard
            let id = valley.contentId,
            let name = valley.title,
            let latitude = valley.latitude,
            let longitude = valley.longitude
        else {
            return nil
        }

        let generatedAt = ISO8601DateFormatter().string(from: Date())

        return RiskSnapshot(
            snapshotID: "risk-\(id)-\(UUID().uuidString)",
            generatedAt: generatedAt,
            valley: RiskSnapshot.Valley(
                id: id,
                name: name,
                latitude: latitude,
                longitude: longitude
            ),
            weatherObservation: RiskSnapshot.WeatherObservation(
                availability: .unavailable,
                source: "기상 API 미결합",
                observedAt: nil,
                precipitationType: nil,
                oneHourRainfallMillimeters: nil,
                temperatureCelsius: nil,
                windSpeedMetersPerSecond: nil
            ),
            water: RiskSnapshot.Water(
                stationObservation: RiskSnapshot.StationWaterLevelObservation(
                    availability: .unavailable,
                    source: "수문 API 미결합",
                    stationCode: nil,
                    stationName: nil,
                    observedAt: nil,
                    waterLevelMeters: nil
                ),
                valleyEstimate: RiskSnapshot.ValleyEstimatedWaterLevel(
                    availability: .unavailable,
                    calculatedAt: nil,
                    referenceObservationAt: nil,
                    waterLevelMeters: nil,
                    methodVersion: nil
                ),
                actualDepth: RiskSnapshot.ActualWaterDepth(
                    availability: .unavailable,
                    source: nil,
                    measuredAt: nil,
                    depthMeters: nil
                ),
                predictions: RiskSnapshot.WaterLevelPredictions(
                    availability: .unavailable,
                    calculatedAt: nil,
                    methodVersion: nil,
                    values: []
                )
            ),
            riskAssessment: RiskSnapshot.RiskAssessment(
                availability: .unavailable,
                assessedAt: nil,
                grade: nil,
                reasons: [],
                recommendedActions: []
            )
        )
    }

    /// 로그에 인증키가 섞여 나가지 않도록 가립니다.
    ///
    /// 수문 API는 인증키를 URL 경로에 담기 때문에 오류 메시지에 그대로 노출될 수 있습니다.
    private func maskCredentials(_ text: String) -> String {
        let credentials = [
            AppConfiguration.kmaAPIHubAuthKey,
            AppConfiguration.kmaForecastServiceKey,
            AppConfiguration.tourAPIServiceKey,
            AppConfiguration.hydrologyServiceKey,
            AppConfiguration.geminiAPIKey
        ]

        return credentials.compactMap { $0 }.reduce(text) { masked, credential in
            guard !credential.isEmpty else { return masked }
            return masked.replacingOccurrences(of: credential, with: "<redacted>")
        }
    }
}

// MARK: - 경상북도 전체 요약

extension ContentViewModel {
    /// 수위 변화량을 볼 구간입니다. 단위는 분입니다.
    private var waterLevelWindowMinutes: Int { 60 }

    /// 경상북도 계곡 전체의 기온·풍속·강수형태·수위를 한 번에 집계해 로그로 남깁니다.
    func fetchGyeongbukSummary() async {
        guard !isLoadingSummary else { return }
        isLoadingSummary = true
        defer { isLoadingSummary = false }

        locationProvider.request()

        let valleys: [ValleyPoint]

        do {
            valleys = try await fetchValleyPoints()
        } catch let networkError as NetworkError {
            print("[요약] 경상북도 계곡 목록 조회 실패: \(networkError.log())")
            return
        } catch {
            print("[요약] 경상북도 계곡 목록 조회 실패: \(maskCredentials("\(error)"))")
            return
        }

        guard !valleys.isEmpty else {
            print("[요약] 좌표가 있는 경상북도 계곡이 없습니다.")
            return
        }

        let fetchStartedAt = Date()
        let issueTime = KMARequestTime.latestTenMinuteGrid()

        // 60분/하루 수위 조회가 관측소 제원을 공유하므로 캐시를 먼저 채워 중복 호출을 막습니다.
        _ = try? await waterLevelStations()

        // 서로 독립인 조회를 동시에 던져 로딩 시간을 가장 느린 하나로 줄입니다.
        async let samplesTask = fetchWeatherSamples(for: valleys, issueTime: issueTime)
        async let waterTask = fetchWaterLevelSummary(for: valleys)
        async let dailyWaterTask = fetchDailyWaterLevelSummary(for: valleys)
        async let rainTask = fetchRainfallSummary(for: valleys)
        async let depthTask = fetchWaterPlaySummary(for: valleys)
        async let floodForecastsTask = fetchFloodForecasts()

        let samples = await samplesTask
        let weather = RegionSummaryBuilder.weather(samples: samples)
        let water = await waterTask
        let rain = await rainTask
        let depth = await depthTask
        let floodForecasts = await floodForecastsTask
        let floodStatuses = floodForecasts.map(RegionSummaryBuilder.floodForecastStatuses)
        let dailyWater = await dailyWaterTask

        dashboardSummary = DashboardSummaryMapper.summary(
            now: Date(),
            water: water,
            dailyWater: dailyWater
        )
        lastCardInputs = CardMappingInputs(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses
        )
        riskValleyCards = DashboardSummaryMapper.riskCards(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses,
            details: valleyDetailByName,
            facilityTags: { [rescue = rescueFacilityStore, fire = fireStationStore] coordinate in
                var tags = rescue?.facilityTags(near: coordinate) ?? []
                let hasRescuer = fire.map {
                    !$0.coordinates(
                        near: coordinate,
                        category: nil,
                        radiusKilometers: Self.rescuerRadiusKilometers
                    ).isEmpty
                } ?? false
                if hasRescuer {
                    tags.append("인근 구조 인력")
                }
                return tags
            },
            userLocation: locationProvider.coordinate
        )
        searchItems = DashboardSummaryMapper.listItems(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses,
            details: valleyDetailByName,
            facilityTags: { [rescue = rescueFacilityStore, fire = fireStationStore] coordinate in
                var tags = rescue?.facilityTags(near: coordinate) ?? []
                let hasRescuer = fire.map {
                    !$0.coordinates(
                        near: coordinate,
                        category: nil,
                        radiusKilometers: Self.rescuerRadiusKilometers
                    ).isEmpty
                } ?? false
                if hasRescuer {
                    tags.append("인근 구조 인력")
                }
                return tags
            }
        )
        searchRegions = DashboardSummaryMapper.regions(from: searchItems)
        searchDetails = DashboardSummaryMapper.detailDisplays(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses,
            details: valleyDetailByName,
            rescueBoxCoordinates: { [store = rescueFacilityStore] coordinate in
                store?.coordinates(near: coordinate) ?? []
            },
            rescuerCoordinates: { [store = fireStationStore] coordinate in
                store?.coordinates(
                    near: coordinate,
                    category: nil,
                    radiusKilometers: Self.rescuerRadiusKilometers
                ) ?? []
            }
        )
        if let summary = dashboardSummary {
            DashboardSnapshotStore.save(
                DashboardSnapshot(
                    savedAt: Date(),
                    summary: summary,
                    riskValleyCards: riskValleyCards,
                    searchItems: searchItems,
                    searchRegions: searchRegions,
                    searchDetails: searchDetails
                )
            )
        }
        print(String(format: "[대시보드] 수집~매핑 %.1f초", Date().timeIntervalSince(fetchStartedAt)))
        printDashboardMapping()

        printSummary(
            issueTime: issueTime,
            weather: weather,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses
        )
        printValleyDetails(
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses
        )
    }

    // MARK: 수집

    private func fetchValleyPoints() async throws -> [ValleyPoint] {
        let valleys: [TourAPIValleyResponseDTO.Valley]
        if let cachedValleys {
            valleys = cachedValleys
        } else {
            let endpoint = try TourAPIEndpoint.valleys(numOfRows: 200)
            let dto: TourAPIValleyResponseDTO = try await networkClient.request(
                for: endpoint.makeURLrequest()
            )
            valleys = dto.response.body.items?.item ?? []
            cachedValleys = valleys
        }

        return valleys.compactMap { valley in
            guard
                let latitude = valley.latitude,
                let longitude = valley.longitude
            else {
                return nil
            }

            let name = valley.title ?? "이름 없음"
            // TourAPI 이미지가 http로 내려와 ATS에 막히므로 https로 승격합니다.
            valleyDetailByName[name] = DashboardValleyDetail(
                address: valley.address,
                imageURL: (valley.firstImageThumbnail ?? valley.firstImage)
                    .map { $0.replacingOccurrences(of: "http://", with: "https://") }
                    .flatMap(URL.init(string:))
            )

            return ValleyPoint(
                name: name,
                coordinate: GeoCoordinate(latitude: latitude, longitude: longitude)
            )
        }
    }

    /// 격자는 변수당 한 장이면 전국을 덮으므로 계곡 수와 무관하게 세 번만 받습니다.
    private func fetchWeatherSamples(
        for valleys: [ValleyPoint],
        issueTime: KMARequestTime
    ) async -> [WeatherGridSample] {
        async let temperatureGrid = fetchWeatherGrid(.temperature, issueTime: issueTime)
        async let windSpeedGrid = fetchWeatherGrid(.windSpeed, issueTime: issueTime)
        async let precipitationGrid = fetchWeatherGrid(.precipitationType, issueTime: issueTime)

        return await RegionSummaryBuilder.weatherSamples(
            valleys: valleys,
            temperatureGrid: temperatureGrid,
            windSpeedGrid: windSpeedGrid,
            precipitationGrid: precipitationGrid
        )
    }

    private func fetchWeatherGrid(
        _ variable: KMAAPIHubEndpoint.WeatherVariable,
        issueTime: KMARequestTime
    ) async -> KMAHubASCIIGridDTO? {
        do {
            let endpoint = try KMAAPIHubEndpoint.tenMinuteObservation(
                issueTime: issueTime,
                variable: variable
            )
            let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
            return try KMAHubASCIIGridDTO(text: text)
        } catch let networkError as NetworkError {
            print("[요약] \(variable.rawValue) 격자 조회 실패: \(networkError.log())")
            return nil
        } catch {
            print("[요약] \(variable.rawValue) 격자 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    /// 관측소 제원을 받은 뒤, 계곡에 걸린 관측소만 골라 시계열을 조회합니다.
    ///
    /// 최신값 하나만 받는 전 관측소 조회로는 변화량을 알 수 없어 관측소별 기간 조회를 씁니다.
    /// 여러 계곡이 같은 관측소를 쓰는 일이 흔해, 중복을 걸러 내면 호출 수가 줄어듭니다.
    private func fetchWaterLevelSummary(for valleys: [ValleyPoint]) async -> RegionWaterLevelSummary? {
        do {
            let stations = try await waterLevelStations()
            let gyeongbukStations = stations.filter(\.isGyeongbuk)
            let stationCodes = RegionSummaryBuilder.nearestStationCodes(
                valleys: valleys,
                stations: gyeongbukStations
            )
            let trends = await fetchWaterLevelTrends(stationCodes: stationCodes)

            return RegionSummaryBuilder.waterLevel(
                valleys: valleys,
                stations: gyeongbukStations,
                trends: trends
            )
        } catch let networkError as NetworkError {
            print("[요약] 수위 자료 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 수위 자료 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    /// 관측소별 최근 한 시간 수위를 동시에 받습니다.
    private func fetchWaterLevelTrends(stationCodes: [String]) async -> [String: WaterLevelTrend] {
        let startTime = KMARequestTime.latestTenMinuteGrid(delayMinutes: waterLevelWindowMinutes + 20)
        let endTime = KMARequestTime.latestTenMinuteGrid()

        return await withTaskGroup(of: WaterLevelTrend?.self) { group in
            for stationCode in stationCodes {
                group.addTask { [weak self] in
                    guard let self else { return nil }

                    guard let endpoint = try? HydrologyEndpoint.observations(
                        .waterLevel,
                        stationCode: stationCode,
                        from: startTime,
                        to: endTime
                    ) else {
                        return nil
                    }

                    let observations: [WaterLevelObservationDTO]? = try? await self.fetchHydrology(endpoint)
                    guard let observations else { return nil }

                    return WaterLevelTrend(stationCode: stationCode, observations: observations)
                }
            }

            return await group.reduce(into: [String: WaterLevelTrend]()) { result, trend in
                guard let trend else { return }
                result[trend.stationCode] = trend
            }
        }
    }

    /// 수위관측소 제원을 캐시에서 돌려주거나 한 번만 받아 옵니다.
    private func waterLevelStations() async throws -> [WaterLevelStationDTO] {
        if let cachedWaterLevelStations {
            return cachedWaterLevelStations
        }

        let stations: [WaterLevelStationDTO] = try await fetchHydrology(
            HydrologyEndpoint.stationList(.waterLevel)
        )
        cachedWaterLevelStations = stations
        return stations
    }

    /// 오늘 0시 대비 수위 변화 요약입니다. 대시보드의 추세 문구와 상승/하강/유지 칩에 씁니다.
    private func fetchDailyWaterLevelSummary(for valleys: [ValleyPoint]) async -> RegionWaterLevelSummary? {
        do {
            let stations = try await waterLevelStations()
            let gyeongbukStations = stations.filter(\.isGyeongbuk)
            let stationCodes = RegionSummaryBuilder.nearestStationCodes(
                valleys: valleys,
                stations: gyeongbukStations
            )
            let trends = await fetchDailyWaterLevelTrends(stationCodes: stationCodes)

            return RegionSummaryBuilder.waterLevel(
                valleys: valleys,
                stations: gyeongbukStations,
                trends: trends
            )
        } catch let networkError as NetworkError {
            print("[요약] 하루 수위 자료 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 하루 수위 자료 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    /// 관측소별로 오늘 0시부터 지금까지 수위를 동시에 받습니다.
    private func fetchDailyWaterLevelTrends(stationCodes: [String]) async -> [String: WaterLevelTrend] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current

        let startTime = KMARequestTime.latestTenMinuteGrid(
            from: calendar.startOfDay(for: Date()),
            delayMinutes: 0
        )
        let endTime = KMARequestTime.latestTenMinuteGrid()

        return await withTaskGroup(of: WaterLevelTrend?.self) { group in
            for stationCode in stationCodes {
                group.addTask { [weak self] in
                    guard let self else { return nil }

                    guard let endpoint = try? HydrologyEndpoint.observations(
                        .waterLevel,
                        stationCode: stationCode,
                        from: startTime,
                        to: endTime
                    ) else {
                        return nil
                    }

                    let observations: [WaterLevelObservationDTO]? = try? await self.fetchHydrology(endpoint)
                    guard let observations else { return nil }

                    return WaterLevelTrend(stationCode: stationCode, observations: observations)
                }
            }

            return await group.reduce(into: [String: WaterLevelTrend]()) { result, trend in
                guard let trend else { return }
                result[trend.stationCode] = trend
            }
        }
    }

    /// 관측소 제원을 받은 뒤, 계곡에 걸린 우량관측소만 골라 시계열을 조회합니다.
    ///
    /// 수위와 같은 방식입니다. 전 관측소 최신 1건 조회로는 누적 강수량을 알 수 없어 기간 조회를 씁니다.
    private func fetchRainfallSummary(for valleys: [ValleyPoint]) async -> RegionRainfallSummary? {
        do {
            let stations: [RainfallStationDTO] = try await fetchHydrology(
                HydrologyEndpoint.stationList(.rainfall)
            )
            let gyeongbukStations = stations.filter(\.isGyeongbuk)
            let stationCodes = RegionSummaryBuilder.nearestStationCodes(
                valleys: valleys,
                stations: gyeongbukStations
            )
            let trends = await fetchRainfallTrends(stationCodes: stationCodes)

            return RegionSummaryBuilder.rainfall(
                valleys: valleys,
                stations: gyeongbukStations,
                trends: trends
            )
        } catch let networkError as NetworkError {
            print("[요약] 강수량 자료 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 강수량 자료 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    /// 관측소별 최근 한 시간 강수량을 동시에 받습니다.
    private func fetchRainfallTrends(stationCodes: [String]) async -> [String: RainfallTrend] {
        let startTime = KMARequestTime.latestTenMinuteGrid(delayMinutes: waterLevelWindowMinutes + 20)
        let endTime = KMARequestTime.latestTenMinuteGrid()

        return await withTaskGroup(of: RainfallTrend?.self) { group in
            for stationCode in stationCodes {
                group.addTask { [weak self] in
                    guard let self else { return nil }

                    guard let endpoint = try? HydrologyEndpoint.observations(
                        .rainfall,
                        stationCode: stationCode,
                        from: startTime,
                        to: endTime
                    ) else {
                        return nil
                    }

                    let observations: [RainfallObservationDTO]? = try? await self.fetchHydrology(endpoint)
                    guard let observations else { return nil }

                    return RainfallTrend(stationCode: stationCode, observations: observations)
                }
            }

            return await group.reduce(into: [String: RainfallTrend]()) { result, trend in
                guard let trend else { return }
                result[trend.stationCode] = trend
            }
        }
    }

    /// 홍수예보 발령 정보입니다.
    ///
    /// 발령이 없으면 API가 응답 코드 `990`을 돌려주고, 그것은 오류가 아니라 빈 배열이 됩니다.
    /// 그래서 "조회 실패"와 "발령 없음"을 구분하려고 실패는 `nil`로 돌려줍니다.
    private func fetchFloodForecasts() async -> [FloodForecastDTO]? {
        do {
            return try await fetchHydrology(HydrologyEndpoint.floodForecasts())
        } catch let networkError as NetworkError {
            print("[요약] 홍수예보 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 홍수예보 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    /// 계곡별 수심을 붙입니다. 캐시가 살아 있으면 네트워크를 타지 않습니다.
    private func fetchWaterPlaySummary(for valleys: [ValleyPoint]) async -> RegionWaterPlaySummary? {
        guard let areas = await loadWaterPlayAreas() else { return nil }

        let matches = RegionSummaryBuilder.waterPlay(valleys: valleys, areas: areas)
        return RegionSummaryBuilder.waterPlaySummary(matches: matches, valleys: valleys)
    }

    /// 물놀이관리지역 목록을 캐시에서 읽고, 없으면 받아서 캐시에 넣습니다.
    private func loadWaterPlayAreas() async -> [WaterPlayAreaDTO]? {
        if let cachedAreas = waterPlayCache.load() {
            print("[요약] 물놀이관리지역 캐시 사용: \(cachedAreas.count)곳 (네트워크 호출 없음)")
            return cachedAreas
        }

        guard let areas = await fetchAllWaterPlayAreas() else { return nil }

        waterPlayCache.save(areas)
        return areas
    }

    /// 시도 단위로만 조회되므로 전부 받아 온 뒤, 계곡에 해당하는 지점만 골라냅니다.
    ///
    /// 한 페이지에 10건씩만 내려오고 페이지 크기를 바꿀 수 없어, 경상북도 240곳이면 24번을 불러야 합니다.
    /// 첫 페이지로 전체 건수를 안 뒤 나머지 페이지를 한꺼번에 받습니다.
    private func fetchAllWaterPlayAreas() async -> [WaterPlayAreaDTO]? {
        do {
            let firstPage = try await fetchWaterPlayPage(pageIndex: 1, totalCount: 0)
            guard firstPage.totalCount > 0 else {
                print("[요약] 물놀이관리지역 자료가 없습니다.")
                return nil
            }

            let pageSize = max(firstPage.result.count, 1)
            let pageCount = (firstPage.totalCount + pageSize - 1) / pageSize
            var areas = firstPage.result

            if pageCount > 1 {
                areas += await withTaskGroup(of: [WaterPlayAreaDTO].self) { group in
                    for pageIndex in 2...pageCount {
                        group.addTask { [weak self] in
                            guard let self else { return [] }
                            let page = try? await self.fetchWaterPlayPage(
                                pageIndex: pageIndex,
                                totalCount: firstPage.totalCount
                            )
                            return page?.result ?? []
                        }
                    }

                    return await group.reduce(into: [WaterPlayAreaDTO]()) { $0 += $1 }
                }
            }

            print("[요약] 물놀이관리지역 새로 받음: \(areas.count)곳 (\(pageCount)회 호출, 하루 동안 캐시)")
            return areas
        } catch let networkError as NetworkError {
            print("[요약] 물놀이관리지역 조회 실패: \(networkError.log())")
            return nil
        } catch {
            print("[요약] 물놀이관리지역 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    private func fetchWaterPlayPage(pageIndex: Int, totalCount: Int) async throws -> WaterPlayResponseDTO {
        let endpoint = WaterPlayEndpoint.managedAreas(
            sidoName: Self.targetSidoName,
            pageIndex: pageIndex,
            totalCount: totalCount
        )
        return try await networkClient.request(for: endpoint.makeURLrequest())
    }

    // MARK: 출력

    /// 위치가 도착했을 때 보관해 둔 요약 입력으로 홈 카드만 다시 정렬합니다. API 재호출 없음.
    private func remapRiskCards(userLocation: GeoCoordinate) {
        guard let inputs = lastCardInputs else { return }

        riskValleyCards = DashboardSummaryMapper.riskCards(
            valleys: inputs.valleys,
            samples: inputs.samples,
            water: inputs.water,
            rain: inputs.rain,
            depth: inputs.depth,
            floodStatuses: inputs.floodStatuses,
            details: valleyDetailByName,
            facilityTags: { [rescue = rescueFacilityStore, fire = fireStationStore] coordinate in
                var tags = rescue?.facilityTags(near: coordinate) ?? []
                let hasRescuer = fire.map {
                    !$0.coordinates(
                        near: coordinate,
                        category: nil,
                        radiusKilometers: Self.rescuerRadiusKilometers
                    ).isEmpty
                } ?? false
                if hasRescuer {
                    tags.append("인근 구조 인력")
                }
                return tags
            },
            userLocation: userLocation
        )
        print("[대시보드] 위치 도착 → 근처 계곡 기준으로 카드 재정렬: " + riskValleyCards.map(\.name).joined(separator: ", "))
    }

    /// 화면(DashBoardView)에 실제로 주입되는 표시 값을 그대로 찍습니다. 화면-데이터 대조용입니다.
    private func printDashboardMapping() {
        guard let summary = dashboardSummary else {
            print("[대시보드] 요약 매핑 결과 없음")
            return
        }

        print("\n========== 대시보드 표시 데이터 ==========")
        print("날짜: \(summary.dateText) | 갱신 시각: \(summary.updatedTimeText)")
        print(
            "헤드라인: \(summary.headlineHighlight) 있어요 | " +
            "게이지 \(Int((summary.gaugeFillRatio * 100).rounded()))% | " +
            "평균 변화(하루) \(summary.levelDeltaText)"
        )
        print("칩(하루 기준): " + summary.trendChips.map(\.text).joined(separator: " · "))
        print("검색 리스트 \(searchItems.count)곳 · 지역 \(searchRegions.count - 1)개 · 구조함 보유 상세 \(searchDetails.values.filter { !$0.rescueBoxCoordinates.isEmpty }.count)곳 · 구조인력 보유 상세 \(searchDetails.values.filter { !$0.rescuerCoordinates.isEmpty }.count)곳")
        print("계곡 카드 \(riskValleyCards.count)곳 (위치 있으면 가까운 순, 없으면 DHRI순):")

        for (index, card) in riskValleyCards.enumerated() {
            let metrics = card.metrics
                .map { "\($0.label) \($0.value)\($0.detail ?? "")" }
                .joined(separator: " | ")
            print("[\(index + 1)] \(card.name) [\(card.riskLabel)] \(card.address)")
            print("    \(metrics)")
            print(
                "    태그: \(card.facilityTags.isEmpty ? "없음" : card.facilityTags.joined(separator: ", ")) | " +
                "사진: \(card.imageURL?.absoluteString ?? "없음")"
            )
        }
        print("==========================================")
    }

    private func printSummary(
        issueTime: KMARequestTime,
        weather: RegionWeatherSummary,
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?
    ) {
        print("\n========== 경상북도 계곡 실황 요약 ==========")
        print("기준시각: \(readableTime(issueTime)) (10분 실황)")
        print("대상 계곡: \(weather.pointCount)곳")
        print("")
        print("기온 평균      \(measurementLine(weather.temperature, unit: "℃"))")
        print("풍속 평균      \(measurementLine(weather.windSpeed, unit: "m/s"))")
        print("강수형태       \(precipitationLine(weather.precipitation))")

        if let water {
            print("수위 평균      \(measurementLine(water.level, unit: "m", fractionDigits: 2))")
            print("주의수위 대비  \(ratioLine(water.attentionRatio))")
            print("수위 변화      \(changeLine(water))")
            print("수위관측소     경상북도 \(water.stationCount)개 (계곡에 걸린 곳 \(water.matches.count)개)")
        } else {
            print("수위 평균      조회 실패")
        }

        if let rain {
            print("10분 강수량    \(measurementLine(rain.latest, unit: "mm"))")
            print("\(waterLevelWindowMinutes)분 누적      \(measurementLine(rain.accumulated, unit: "mm"))" +
                  "  지금 비 \(rain.rainingCount)곳 · 최근 비 \(rain.recentlyRainedCount)곳")
            print("우량관측소     경상북도 \(rain.stationCount)개 (계곡에 걸린 곳 \(rain.matches.count)개)")
        } else {
            print("10분 강수량    조회 실패")
        }

        if let depth {
            print("수심 얕은 곳   \(measurementLine(depth.averageDepth, unit: "m"))")
            print("수심 깊은 곳   \(measurementLine(depth.maximumDepth, unit: "m"))")
            print("위험지역 \(depth.dangerZoneCount)곳 · 얕아 보이나 깊은 구간 있음 \(depth.deceptiveCount)곳")
        } else {
            print("수심           조회 실패")
        }

        if let water, !water.unmatchedValleyNames.isEmpty {
            let radius = Int(NearestStationFinder.defaultMaximumDistance)
            print("반경 \(radius)km 안 수위관측소 없음: \(water.unmatchedValleyNames.joined(separator: ", "))")
        }

        if let rain, !rain.unmatchedValleyNames.isEmpty {
            let radius = Int(NearestStationFinder.defaultMaximumDistance)
            print("반경 \(radius)km 안 우량관측소 없음: \(rain.unmatchedValleyNames.joined(separator: ", "))")
        }

        if let depth, !depth.unmatchedValleyNames.isEmpty {
            let radius = Int(RegionSummaryBuilder.waterPlayMaximumDistance)
            print("반경 \(radius)km 안 물놀이지점 없음: \(depth.unmatchedValleyNames.joined(separator: ", "))")
        }

        printFloodForecastLine(floodStatuses, water: water)
        print("==========================================")
    }

    private func printValleyDetails(
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?
    ) {
        let waterByValley = (water?.matches ?? []).reduce(into: [String: ValleyWaterLevel]()) { result, match in
            result[match.valleyName] = match
        }
        let rainByValley = (rain?.matches ?? []).reduce(into: [String: ValleyRainfall]()) { result, match in
            result[match.valleyName] = match
        }
        let depthByValley = (depth?.matches ?? []).reduce(into: [String: ValleyWaterPlay]()) { result, match in
            result[match.valleyName] = match
        }

        print("\n---------- 계곡별 상세 ----------")
        for (index, sample) in samples.enumerated() {
            print(
                """

                [\(index + 1)] \(sample.valleyName) (격자 \(sample.gridX),\(sample.gridY))
                기온 \(number(sample.temperature, unit: "℃")) | \
                풍속 \(number(sample.windSpeed, unit: "m/s")) | \
                강수형태 \(sample.precipitationType?.label ?? "값 없음")
                """
            )

            if let match = waterByValley[sample.valleyName] {
                let ratio = match.attentionRatio.map { "주의수위 대비 \(Int(($0 * 100).rounded()))%" }
                    ?? "기준수위 미설정"
                let observed = match.observedAt.map { " | \(clockTime($0)) 관측" } ?? ""
                print(
                    "수위 \(number(match.waterLevel, unit: "m", fractionDigits: 2)) " +
                    "\(changeMark(match.change)) | \(ratio) | " +
                    "\(match.stationName) \(number(match.distance, unit: "km"))\(observed)"
                )
                print(
                    "  유량 \(number(match.flowRate, unit: "㎥/s", fractionDigits: 2)) | " +
                    "관측 \(match.changeSampleCount)건 | 기준수위 \(warningLevelLine(match))"
                )

                // 홍수예보는 관측소 코드로만 붙입니다. 계곡 최근접 관측소에 발령이 없으면 줄을 생략합니다.
                if let status = floodStatuses?[match.stationCode], status.isActive {
                    let forecast = status.forecastAt.map { " | \(clockTime($0)) 도달예상" } ?? ""
                    let river = status.riverName.map { " | \($0)" } ?? ""
                    print("  ⚠ 홍수예보 \(status.kind)\(river)\(forecast)")
                }
            } else {
                print("수위 반경 밖")
            }

            if let match = rainByValley[sample.valleyName] {
                // 미관측 관측소가 있어 누적 0mm와 값 없음을 구분해 씁니다.
                let accumulated = match.accumulated
                    .map { String(format: "%.1fmm", $0) } ?? "미관측"
                let observed = match.observedAt.map { " | \(clockTime($0)) 관측" } ?? ""
                print(
                    "강수 10분 \(number(match.latestRainfall, unit: "mm")) / " +
                    "\(waterLevelWindowMinutes)분 누적 \(accumulated) (\(match.sampleCount)건) | " +
                    "\(match.stationName) \(number(match.distance, unit: "km"))\(observed)"
                )
            } else {
                print("강수 반경 밖")
            }

            if let match = depthByValley[sample.valleyName] {
                let flags = [
                    match.isDangerZone ? "위험지역" : nil,
                    match.isDeceptive ? "얕아 보이나 깊은 구간" : nil
                ]
                .compactMap { $0 }
                .joined(separator: " · ")

                print(
                    "수심 얕은 곳 \(number(match.averageDepth, unit: "m")) / " +
                    "깊은 곳 \(number(match.maximumDepth, unit: "m"))" +
                    (flags.isEmpty ? "" : " | \(flags)") +
                    " | \(match.areaName) \(number(match.distance, unit: "km"))"
                )
            } else {
                print("수심 반경 밖")
            }
        }
        print("--------------------------------")
    }

    // MARK: 포맷

    private func readableTime(_ time: KMARequestTime) -> String {
        let date = time.date
        let clock = time.time

        guard date.count == 8, clock.count == 4 else {
            return time.dateTime
        }

        let year = date.prefix(4)
        let month = date.dropFirst(4).prefix(2)
        let day = date.suffix(2)
        return "\(year)-\(month)-\(day) \(clock.prefix(2)):\(clock.suffix(2))"
    }

    private func measurementLine(
        _ summary: MeasurementSummary,
        unit: String,
        fractionDigits: Int = 1
    ) -> String {
        guard summary.average != nil else {
            return "값 없음"
        }

        let range = [summary.minimum, summary.maximum]
            .compactMap { $0 }
            .map { String(format: "%.\(fractionDigits)f", $0) }
            .joined(separator: " ~ ")

        return "\(number(summary.average, unit: unit, fractionDigits: fractionDigits))" +
            "  (\(range), \(summary.count)곳)"
    }

    private func ratioLine(_ summary: MeasurementSummary) -> String {
        guard let average = summary.average else {
            return "기준수위를 가진 관측소 없음"
        }

        return "\(Int((average * 100).rounded()))%  (\(summary.count)곳 기준)"
    }

    private func precipitationLine(_ summary: PrecipitationSummary) -> String {
        guard let dominant = summary.dominant else {
            return "값 없음"
        }

        let distribution = summary.distribution
            .map { "\($0.type.label) \($0.count)곳" }
            .joined(separator: " · ")

        return "\(dominant.label)  (\(distribution) / 강수 \(summary.precipitatingCount)곳)"
    }

    /// 관측소의 기준수위 네 단계입니다.
    ///
    /// 경상북도 수위관측소 중 3할 정도는 기준수위가 설정돼 있지 않아, 없는 경우를 따로 적습니다.
    private func warningLevelLine(_ match: ValleyWaterLevel) -> String {
        let levels = [
            ("주의", match.attentionLevel),
            ("경계", match.warningLevel),
            ("경보", match.alertLevel),
            ("심각", match.seriousLevel)
        ]
        .compactMap { name, level in
            level.map { "\(name) \(String(format: "%.2f", $0))m" }
        }

        return levels.isEmpty ? "미설정 관측소" : levels.joined(separator: " · ")
    }

    /// 홍수예보 발령 한 줄입니다.
    ///
    /// 발령이 없는 것과 조회에 실패한 것은 다른 상태라 구분해 적습니다.
    private func printFloodForecastLine(
        _ statuses: [String: FloodForecastStatus]?,
        water: RegionWaterLevelSummary?
    ) {
        guard let statuses else {
            print("홍수예보       조회 실패")
            return
        }

        let active = statuses.values.filter(\.isActive)
        guard !active.isEmpty else {
            print("홍수예보       발령 없음")
            return
        }

        // 계곡의 최근접 관측소에 걸린 발령만 계곡별 상세에 나타납니다.
        let valleyStationCodes = Set((water?.matches ?? []).map(\.stationCode))
        let matchedCount = active.filter { valleyStationCodes.contains($0.stationCode) }.count

        print("홍수예보       발령 \(active.count)건 (계곡에 걸린 곳 \(matchedCount)곳)")
        for status in active.sorted(by: { ($0.announcedAt ?? "") > ($1.announcedAt ?? "") }) {
            let river = status.riverName.map { " · \($0)" } ?? ""
            print("  \(status.kind) | \(status.stationName ?? status.stationCode)\(river)")
        }
    }

    /// 요약용 수위 변화 한 줄입니다.
    private func changeLine(_ water: RegionWaterLevelSummary) -> String {
        guard let average = water.change.average else {
            return "변화량을 잰 관측소 없음"
        }

        let range = [water.change.minimum, water.change.maximum]
            .compactMap { $0 }
            .map { String(format: "%+.2f", $0) }
            .joined(separator: " ~ ")

        return String(format: "%+.2fm", average) +
            "  (\(range), \(water.change.count)곳 / 최근 \(waterLevelWindowMinutes)분)" +
            "  상승 \(water.risingCount) · 하강 \(water.fallingCount) · 유지 \(water.steadyCount)"
    }

    /// 계곡별 상세용 변화량 표시입니다. 오르내림을 기호로 먼저 보여 줍니다.
    private func changeMark(_ change: Double?) -> String {
        guard let change else {
            return "(변화량 없음)"
        }

        guard change != 0 else {
            return "(변화 없음/\(waterLevelWindowMinutes)분)"
        }

        let symbol = change > 0 ? "▲" : "▼"
        return String(format: "(%@%+.2fm/%d분)", symbol, change, waterLevelWindowMinutes)
    }

    /// `yyyyMMddHHmm`에서 시:분만 꺼냅니다.
    private func clockTime(_ timestamp: String) -> String {
        guard timestamp.count >= 12 else { return timestamp }

        let clock = timestamp.suffix(4)
        return "\(clock.prefix(2)):\(clock.suffix(2))"
    }

    private func number(_ value: Double?, unit: String, fractionDigits: Int = 1) -> String {
        guard let value else { return "값 없음" }
        return String(format: "%.\(fractionDigits)f", value) + unit
    }
}
