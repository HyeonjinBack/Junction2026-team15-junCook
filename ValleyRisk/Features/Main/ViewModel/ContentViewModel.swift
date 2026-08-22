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
    private let networkClient: NetworkClient
    private let geminiRiskChatService: GeminiRiskChatService
    private var firstLoadedValley: TourAPIValleyResponseDTO.Valley?
    @Published private(set) var riskSnapshots: [RiskSnapshot] = []
    @Published private(set) var isLoadingValleys = false
    @Published private(set) var valleyLoadErrorMessage: String?

    init(
        networkClient: NetworkClient? = nil,
        geminiRiskChatService: GeminiRiskChatService? = nil
    ) {
        let networkClient = networkClient ?? NetworkClient()
        self.networkClient = networkClient
        self.geminiRiskChatService = geminiRiskChatService
            ?? GeminiRiskChatService(networkClient: networkClient)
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
            let endpoint = try TourAPIEndpoint.valleys()
            let request = try endpoint.makeURLrequest()
            let dto: TourAPIValleyResponseDTO = try await networkClient.request(for: request)
            let valleys = dto.response.body.items?.item ?? []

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
