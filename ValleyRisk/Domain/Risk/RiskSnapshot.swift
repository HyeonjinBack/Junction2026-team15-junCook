//
//  RiskSnapshot.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// 계산 계층이 확정한 한 시점의 계곡 안전 정보입니다.
///
/// Gemini에는 이 값의 수치가 전달되지 않습니다. 앱의 결정론적 답변 계층만 읽고,
/// 각 수치와 위험등급을 계산하거나 변경하지 않습니다.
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
    }

    struct StationWaterLevelObservation: Codable, Equatable, Sendable {
        let availability: Availability
        let source: String
        let stationCode: String?
        let stationName: String?
        /// 관측소 수위의 실제 관측 기준 시각(ISO 8601)
        let observedAt: String?
        let waterLevelMeters: Double?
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

        init(
            stationObservation: StationWaterLevelObservation,
            valleyEstimate: ValleyEstimatedWaterLevel,
            actualDepth: ActualWaterDepth,
            actualDepthRange: ActualWaterDepthRange? = nil,
            predictions: WaterLevelPredictions
        ) {
            self.stationObservation = stationObservation
            self.valleyEstimate = valleyEstimate
            self.actualDepth = actualDepth
            self.actualDepthRange = actualDepthRange
            self.predictions = predictions
        }
    }

    struct RiskAssessment: Codable, Equatable, Sendable {
        let availability: Availability
        /// 결정론적 위험 계산이 수행된 시각(ISO 8601)
        let assessedAt: String?
        let grade: String?
        let reasons: [String]
        let recommendedActions: [String]
    }

    let snapshotID: String
    /// 이 스냅샷을 생성한 시각(ISO 8601)
    let generatedAt: String
    let valley: Valley
    let weatherObservation: WeatherObservation
    let water: Water
    let riskAssessment: RiskAssessment
}
