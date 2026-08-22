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

    let networkClient: NetworkClient
    /// 물놀이관리지역은 정적 자료이자 호출 수가 가장 많은 조회라 캐시를 끼웁니다.
    let waterPlayCache: WaterPlayAreaCache
    @Published private(set) var riskSnapshots: [RiskSnapshot] = []
    @Published private(set) var isLoadingValleys = false
    @Published private(set) var valleyLoadErrorMessage: String?
    // 아래 6개는 분리된 extension 파일(SummaryPipeline/CardMapping)에서 대입하므로
    // setter를 internal로 둡니다. 뷰에서는 읽기만 하세요.
    @Published var dashboardSummary: DashboardSummaryDisplay?
    @Published var riskValleyCards: [RiskValleyCardDisplay] = []
    @Published var searchItems: [ValleyListItemDisplay] = []
    @Published var searchRegions: [String] = []
    @Published var searchDetails: [String: ValleyDetailDisplay] = [:]
    /// `printValleyDetails`가 콘솔에 출력한 계곡별 원문을 그대로 보관합니다.
    @Published var valleyDetailTexts: [String: String] = [:]
    @Published var isLoadingSummary = false

    /// TourAPI 원본 캐시입니다. 계곡 목록 경로와 요약 경로가 같은 집합을 공유합니다.
    var cachedValleys: [TourAPIValleyResponseDTO.Valley]?
    /// 계곡 이름별 주소·사진(TourAPI 원본)입니다. 카드 매핑에 씁니다.
    var valleyDetailByName: [String: DashboardValleyDetail] = [:]
    /// 수위관측소 제원 캐시입니다. 60분 요약과 하루 요약이 같은 목록을 씁니다.
    var cachedWaterLevelStations: [WaterLevelStationDTO]?
    /// 인명구조함·위험표지판 번들 데이터입니다. 한 번만 로드합니다.
    lazy var rescueFacilityStore = RescueFacilityStore.loadFromBundle()
    /// 소방서·119안전센터 좌표 번들 데이터입니다. "인근 구조 인력"에 씁니다.
    lazy var fireStationStore = RescueFacilityStore.loadFromBundle(resource: "FireStations")

    /// 카드·리스트 태그를 우선순위대로 만들고, 칩 줄 폭을 넘지 않게 앞의 두 개만 남깁니다.
    func facilityTags(near coordinate: GeoCoordinate) -> [String] {
        var tags: [String] = []

        if let rescue = rescueFacilityStore,
           !rescue.coordinates(near: coordinate, category: RescueFacilityStore.rescueBoxCategory).isEmpty {
            tags.append("인명 구조함")
        }
        if let fire = fireStationStore,
           !fire.coordinates(
               near: coordinate,
               category: nil,
               radiusKilometers: RescueFacilityStore.rescuerRadiusKilometers
           ).isEmpty {
            tags.append("인근 구조 인력")
        }
        return tags
    }

    /// 홈 카드를 "내 근처" 순으로 정렬하기 위한 현재 위치 공급자입니다.
    let locationProvider: LocationProvider
    private var locationCancellable: AnyCancellable?
    /// 위치가 요약보다 늦게 도착하면 API 재호출 없이 카드만 다시 매핑하기 위한 입력 보관입니다.
    var lastCardInputs: CardMappingInputs?

    struct CardMappingInputs {
        let valleys: [ValleyPoint]
        let samples: [WeatherGridSample]
        let water: RegionWaterLevelSummary?
        let rain: RegionRainfallSummary?
        let depth: RegionWaterPlaySummary?
        let floodStatuses: [String: FloodForecastStatus]?
    }

    init(
        networkClient: NetworkClient? = nil,
        waterPlayCache: WaterPlayAreaCache = WaterPlayAreaCache(sidoName: ContentViewModel.targetSidoName),
        locationProvider: LocationProvider? = nil
    ) {
        let networkClient = networkClient ?? NetworkClient()
        self.networkClient = networkClient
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
            valleyDetailTexts = snapshot.valleyDetailTexts ?? [:]
        }
    }

    /// 향후 챗봇 화면에서 계산이 끝난 스냅샷과 질문을 전달하는 진입점입니다.
    @discardableResult
    /// 홈의 Gemini 버튼을 직접 눌렀을 때만 API를 한 번 호출합니다.
    ///
    /// 아직 계산식 통합 전이므로 TourAPI에서 받은 계곡 식별 정보만 사실로 넣고,
    /// 기상·수문·위험 정보는 명시적으로 `unavailable`로 전달합니다.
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
        } catch let networkError as NetworkError {
            valleyLoadErrorMessage = "계곡 목록을 불러오지 못했습니다."
            print("[TourAPI] 경상북도 계곡 조회 실패: \(networkError.log())")
        } catch {
            valleyLoadErrorMessage = "계곡 목록을 불러오지 못했습니다."
            print("[TourAPI] 경상북도 계곡 조회 실패: \(error.localizedDescription)")
        }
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
                longitude: longitude,
                address: valley.address,
                region: DashboardSummaryMapper.region(fromAddress: valley.address),
                imageURL: (valley.firstImageThumbnail ?? valley.firstImage)?
                    .replacingOccurrences(of: "http://", with: "https://")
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
    func maskCredentials(_ text: String) -> String {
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
    /// 수위 변화량을 볼 구간입니다. 표기와 함께 매퍼 상수를 공유합니다.
    /// 경상북도 계곡 전체의 기온·풍속·강수형태·수위를 한 번에 집계해 로그로 남깁니다.
    // MARK: 수집

    /// 격자는 변수당 한 장이면 전국을 덮으므로 계곡 수와 무관하게 세 번만 받습니다.
    /// 관측소 제원을 받은 뒤, 계곡에 걸린 관측소만 골라 시계열을 조회합니다.
    ///
    /// 최신값 하나만 받는 전 관측소 조회로는 변화량을 알 수 없어 관측소별 기간 조회를 씁니다.
    /// 여러 계곡이 같은 관측소를 쓰는 일이 흔해, 중복을 걸러 내면 호출 수가 줄어듭니다.
    /// 관측소별 최근 한 시간 수위를 동시에 받습니다.
    /// 수위관측소 제원을 캐시에서 돌려주거나 한 번만 받아 옵니다.
    /// 오늘 0시 대비 수위 변화 요약입니다. 대시보드의 추세 문구와 상승/하강/유지 칩에 씁니다.
    /// 관측소별로 오늘 0시부터 지금까지 수위를 동시에 받습니다.
    /// 관측소 제원을 받은 뒤, 계곡에 걸린 우량관측소만 골라 시계열을 조회합니다.
    ///
    /// 수위와 같은 방식입니다. 전 관측소 최신 1건 조회로는 누적 강수량을 알 수 없어 기간 조회를 씁니다.
    /// 관측소별 최근 한 시간 강수량을 동시에 받습니다.
    /// 홍수예보 발령 정보입니다.
    ///
    /// 발령이 없으면 API가 응답 코드 `990`을 돌려주고, 그것은 오류가 아니라 빈 배열이 됩니다.
    /// 그래서 "조회 실패"와 "발령 없음"을 구분하려고 실패는 `nil`로 돌려줍니다.
    /// 계곡별 수심을 붙입니다. 캐시가 살아 있으면 네트워크를 타지 않습니다.
    /// 물놀이관리지역 목록을 캐시에서 읽고, 없으면 받아서 캐시에 넣습니다.
    /// 시도 단위로만 조회되므로 전부 받아 온 뒤, 계곡에 해당하는 지점만 골라냅니다.
    ///
    /// 한 페이지에 10건씩만 내려오고 페이지 크기를 바꿀 수 없어, 경상북도 240곳이면 24번을 불러야 합니다.
    /// 첫 페이지로 전체 건수를 안 뒤 나머지 페이지를 한꺼번에 받습니다.
    // MARK: 출력

    /// 위치가 도착했을 때 보관해 둔 요약 입력으로 홈 카드만 다시 정렬합니다. API 재호출 없음.
    /// 화면(DashBoardView)에 실제로 주입되는 표시 값을 그대로 찍습니다. 화면-데이터 대조용입니다.
    // MARK: 포맷

    /// 관측소의 기준수위 네 단계입니다.
    ///
    /// 경상북도 수위관측소 중 3할 정도는 기준수위가 설정돼 있지 않아, 없는 경우를 따로 적습니다.
    /// 홍수예보 발령 한 줄입니다.
    ///
    /// 발령이 없는 것과 조회에 실패한 것은 다른 상태라 구분해 적습니다.
    /// 요약용 수위 변화 한 줄입니다.
    /// 계곡별 상세용 변화량 표시입니다. 오르내림을 기호로 먼저 보여 줍니다.
    /// `yyyyMMddHHmm`에서 시:분만 꺼냅니다.
}
