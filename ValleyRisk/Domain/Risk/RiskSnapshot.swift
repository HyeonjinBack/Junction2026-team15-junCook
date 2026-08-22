//
//  RiskSnapshot.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// 계산 계층이 확정한 한 시점의 계곡 안전 정보입니다.
///
/// 대시보드와 챗봇이 같은 원천 데이터를 사용하도록, 대시보드 표시를 만드는 계곡별
/// 기상·강우·수문·물놀이 참고 수심·홍수예보·위험도·안전시설 정보를 함께 보관합니다.
nonisolated struct RiskSnapshot: Codable, Equatable, Sendable {
    enum Availability: String, Codable, Sendable {
        case available
        case unavailable
        case stale
    }

    struct Valley: Codable, Equatable, Sendable {
        let id: String
        let name: String
        let latitude: Double
        let longitude: Double
        let address: String?
        let region: String?
        let imageURL: String?

        init(
            id: String,
            name: String,
            latitude: Double,
            longitude: Double,
            address: String? = nil,
            region: String? = nil,
            imageURL: String? = nil
        ) {
            self.id = id
            self.name = name
            self.latitude = latitude
            self.longitude = longitude
            self.address = address
            self.region = region
            self.imageURL = imageURL
        }
    }

    struct WeatherObservation: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String
        /// 실제 관측 기준 시각(ISO 8601)
        let observedAt: String?
        let precipitationType: String?
        let oneHourRainfallMillimeters: Double?
        let temperatureCelsius: Double?
        let windSpeedMetersPerSecond: Double?
        let gridX: Int?
        let gridY: Int?

        init(
            availability: Availability,
            source: String,
            observedAt: String?,
            precipitationType: String?,
            oneHourRainfallMillimeters: Double?,
            temperatureCelsius: Double?,
            windSpeedMetersPerSecond: Double?,
            gridX: Int? = nil,
            gridY: Int? = nil
        ) {
            self.availability = availability
            self.source = source
            self.observedAt = observedAt
            self.precipitationType = precipitationType
            self.oneHourRainfallMillimeters = oneHourRainfallMillimeters
            self.temperatureCelsius = temperatureCelsius
            self.windSpeedMetersPerSecond = windSpeedMetersPerSecond
            self.gridX = gridX
            self.gridY = gridY
        }
    }

    /// 최근접 우량관측소의 강수 관측입니다. 기상 격자 관측과 출처가 달라 분리합니다.
    struct RainfallObservation: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String
        let observedAt: String?
        let retrievedAt: String?
        let stationCode: String?
        let stationName: String?
        let matchDistanceKilometers: Double?
        let latestTenMinuteMillimeters: Double?
        let accumulatedSixtyMinuteMillimeters: Double?
        let sampleCount: Int

        static let unavailable = RainfallObservation(
            availability: .unavailable,
            source: "한강홍수통제소 표준수문DB 우량",
            observedAt: nil,
            retrievedAt: nil,
            stationCode: nil,
            stationName: nil,
            matchDistanceKilometers: nil,
            latestTenMinuteMillimeters: nil,
            accumulatedSixtyMinuteMillimeters: nil,
            sampleCount: 0
        )
    }

    struct StationWaterLevelObservation: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String
        let stationCode: String?
        let stationName: String?
        /// 관측소 수위의 실제 관측 기준 시각(ISO 8601)
        let observedAt: String?
        let waterLevelMeters: Double?
        let matchDistanceKilometers: Double?
        let changeSixtyMinuteMeters: Double?
        let changeSinceStartOfDayMeters: Double?
        let changeSampleCount: Int
        let dailyChangeSampleCount: Int
        let flowRateCubicMetersPerSecond: Double?
        let attentionLevelMeters: Double?
        let warningLevelMeters: Double?
        let alertLevelMeters: Double?
        let seriousLevelMeters: Double?
        let attentionRatio: Double?

        init(
            availability: Availability,
            source: String,
            stationCode: String?,
            stationName: String?,
            observedAt: String?,
            waterLevelMeters: Double?,
            matchDistanceKilometers: Double? = nil,
            changeSixtyMinuteMeters: Double? = nil,
            changeSinceStartOfDayMeters: Double? = nil,
            changeSampleCount: Int = 0,
            dailyChangeSampleCount: Int = 0,
            flowRateCubicMetersPerSecond: Double? = nil,
            attentionLevelMeters: Double? = nil,
            warningLevelMeters: Double? = nil,
            alertLevelMeters: Double? = nil,
            seriousLevelMeters: Double? = nil,
            attentionRatio: Double? = nil
        ) {
            self.availability = availability
            self.source = source
            self.stationCode = stationCode
            self.stationName = stationName
            self.observedAt = observedAt
            self.waterLevelMeters = waterLevelMeters
            self.matchDistanceKilometers = matchDistanceKilometers
            self.changeSixtyMinuteMeters = changeSixtyMinuteMeters
            self.changeSinceStartOfDayMeters = changeSinceStartOfDayMeters
            self.changeSampleCount = changeSampleCount
            self.dailyChangeSampleCount = dailyChangeSampleCount
            self.flowRateCubicMetersPerSecond = flowRateCubicMetersPerSecond
            self.attentionLevelMeters = attentionLevelMeters
            self.warningLevelMeters = warningLevelMeters
            self.alertLevelMeters = alertLevelMeters
            self.seriousLevelMeters = seriousLevelMeters
            self.attentionRatio = attentionRatio
        }
    }

    struct ValleyEstimatedWaterLevel: Codable, Equatable, Sendable {
        let availability: Availability
        /// 계곡 수위 추정값을 계산한 시각(ISO 8601)
        let calculatedAt: String?
        /// 추정에 사용한 가장 최근 관측 기준 시각(ISO 8601)
        let referenceObservationAt: String?
        let waterLevelMeters: Double?
        let methodVersion: String?
    }

    struct ActualWaterDepth: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String?
        /// 현장 수심을 직접 측정한 시각(ISO 8601)
        let measuredAt: String?
        let depthMeters: Double?
    }

    /// 계산 계층이 미리 확정한 실제 수심의 최저·최고 범위입니다.
    ///
    /// 관측소 수위나 예측 수위로부터 챗봇이 임의 계산하지 않도록 별도 값으로 구분합니다.
    struct ActualWaterDepthRange: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String?
        /// 범위 집계 시작 시각(ISO 8601)
        let periodStartedAt: String?
        /// 범위 집계 종료 시각(ISO 8601)
        let periodEndedAt: String?
        let minimumDepthMeters: Double?
        let maximumDepthMeters: Double?
    }

    /// 생활안전지도 물놀이관리지역에 등록된 정적 참고 수심입니다.
    /// 실시간 현장 측정 수심이나 최저·최고 실측 범위로 해석하면 안 됩니다.
    struct WaterPlayReference: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String
        let retrievedAt: String?
        let areaName: String?
        let placeType: String?
        let matchDistanceKilometers: Double?
        let averageDepthMeters: Double?
        let maximumDepthMeters: Double?
        let isDangerZone: Bool?
        let isDeceptive: Bool?

        static let unavailable = WaterPlayReference(
            availability: .unavailable,
            source: "생활안전지도 물놀이관리지역",
            retrievedAt: nil,
            areaName: nil,
            placeType: nil,
            matchDistanceKilometers: nil,
            averageDepthMeters: nil,
            maximumDepthMeters: nil,
            isDangerZone: nil,
            isDeceptive: nil
        )
    }

    struct WaterLevelPrediction: Codable, Equatable, Sendable {
        /// 예측 대상 시각(ISO 8601)
        let forecastAt: String
        let waterLevelMeters: Double
    }

    struct WaterLevelPredictions: Codable, Equatable, Sendable {
        let availability: Availability
        /// 예측값을 계산한 시각(ISO 8601)
        let calculatedAt: String?
        let methodVersion: String?
        let values: [WaterLevelPrediction]
    }

    struct Water: Codable, Equatable, Sendable {
        let stationObservation: StationWaterLevelObservation
        let valleyEstimate: ValleyEstimatedWaterLevel
        let actualDepth: ActualWaterDepth
        let actualDepthRange: ActualWaterDepthRange?
        let predictions: WaterLevelPredictions
        let waterPlayReference: WaterPlayReference

        init(
            stationObservation: StationWaterLevelObservation,
            valleyEstimate: ValleyEstimatedWaterLevel,
            actualDepth: ActualWaterDepth,
            actualDepthRange: ActualWaterDepthRange? = nil,
            predictions: WaterLevelPredictions,
            waterPlayReference: WaterPlayReference = .unavailable
        ) {
            self.stationObservation = stationObservation
            self.valleyEstimate = valleyEstimate
            self.actualDepth = actualDepth
            self.actualDepthRange = actualDepthRange
            self.predictions = predictions
            self.waterPlayReference = waterPlayReference
        }
    }

    struct FloodForecast: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String
        let retrievedAt: String?
        let stationCode: String?
        let stationName: String?
        let riverName: String?
        let kind: String?
        let isActive: Bool?
        let announcedAt: String?
        let forecastAt: String?

        static let unavailable = FloodForecast(
            availability: .unavailable,
            source: "한강홍수통제소 홍수예보",
            retrievedAt: nil,
            stationCode: nil,
            stationName: nil,
            riverName: nil,
            kind: nil,
            isActive: nil,
            announcedAt: nil,
            forecastAt: nil
        )
    }

    struct Coordinate: Codable, Equatable, Sendable {
        let latitude: Double
        let longitude: Double
    }

    struct SafetyFacilities: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String
        let retrievedAt: String?
        let matchRadiusKilometers: Double
        let tags: [String]
        let rescueBoxCoordinates: [Coordinate]

        static let unavailable = SafetyFacilities(
            availability: .unavailable,
            source: "공공데이터포털 인명구조함·위험표지판 표준데이터",
            retrievedAt: nil,
            matchRadiusKilometers: 5,
            tags: [],
            rescueBoxCoordinates: []
        )
    }

    /// 대시보드 상단의 경상북도 전체 수위 요약을 재현하는 계산 결과입니다.
    ///
    /// 계곡별 값과 지역 평균을 섞지 않도록 별도 영역에 보관합니다.
    struct RegionalDashboardSummary: Codable, Equatable, Sendable {
        let availability: Availability
        let calculatedAt: String?
        let recentWindowMinutes: Int
        let averageWaterLevelMeters: Double?
        let averageAttentionRatio: Double?
        let recentChangeAverageMeters: Double?
        let todayChangeAverageMeters: Double?
        /// 화면에 실제로 표시한 변화량입니다. 오늘 자료가 없으면 최근 구간 자료를 씁니다.
        let displayedChangeMeters: Double?
        /// `since_start_of_day`, `recent_window`, `unavailable` 중 하나입니다.
        let displayedChangeBasis: String
        let risingCount: Int
        let fallingCount: Int
        let steadyCount: Int
        let waterStationCount: Int
        let matchedValleyCount: Int
        let unmatchedValleyNames: [String]

        static let unavailable = RegionalDashboardSummary(
            availability: .unavailable,
            calculatedAt: nil,
            recentWindowMinutes: 60,
            averageWaterLevelMeters: nil,
            averageAttentionRatio: nil,
            recentChangeAverageMeters: nil,
            todayChangeAverageMeters: nil,
            displayedChangeMeters: nil,
            displayedChangeBasis: "unavailable",
            risingCount: 0,
            fallingCount: 0,
            steadyCount: 0,
            waterStationCount: 0,
            matchedValleyCount: 0,
            unmatchedValleyNames: []
        )
    }

    struct RiskAssessment: Codable, Equatable, Sendable {
        let availability: Availability
        /// 결정론적 위험 계산이 수행된 시각(ISO 8601)
        let assessedAt: String?
        let dhri: Double?
        let grade: String?
        let safetyLabel: String?
        let missingInputs: [String]
        let methodVersion: String?
        let reasons: [String]
        let recommendedActions: [String]

        init(
            availability: Availability,
            assessedAt: String?,
            grade: String?,
            reasons: [String],
            recommendedActions: [String],
            dhri: Double? = nil,
            safetyLabel: String? = nil,
            missingInputs: [String] = [],
            methodVersion: String? = nil
        ) {
            self.availability = availability
            self.assessedAt = assessedAt
            self.dhri = dhri
            self.grade = grade
            self.safetyLabel = safetyLabel
            self.missingInputs = missingInputs
            self.methodVersion = methodVersion
            self.reasons = reasons
            self.recommendedActions = recommendedActions
        }
    }

    let schemaVersion: String
    let snapshotID: String
    /// 이 스냅샷을 생성한 시각(ISO 8601)
    let generatedAt: String
    let valley: Valley
    let weatherObservation: WeatherObservation
    let rainfallObservation: RainfallObservation
    let water: Water
    let floodForecast: FloodForecast
    let safetyFacilities: SafetyFacilities
    let regionalDashboardSummary: RegionalDashboardSummary
    let riskAssessment: RiskAssessment

    init(
        snapshotID: String,
        generatedAt: String,
        valley: Valley,
        weatherObservation: WeatherObservation,
        water: Water,
        riskAssessment: RiskAssessment,
        schemaVersion: String = "risk-context-v2",
        rainfallObservation: RainfallObservation = .unavailable,
        floodForecast: FloodForecast = .unavailable,
        safetyFacilities: SafetyFacilities = .unavailable,
        regionalDashboardSummary: RegionalDashboardSummary = .unavailable
    ) {
        self.schemaVersion = schemaVersion
        self.snapshotID = snapshotID
        self.generatedAt = generatedAt
        self.valley = valley
        self.weatherObservation = weatherObservation
        self.rainfallObservation = rainfallObservation
        self.water = water
        self.floodForecast = floodForecast
        self.safetyFacilities = safetyFacilities
        self.regionalDashboardSummary = regionalDashboardSummary
        self.riskAssessment = riskAssessment
    }
}
