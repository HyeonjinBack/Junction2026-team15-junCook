//
//  RiskIndexCalculator.swift
//  ValleyRisk
//

import Foundation

/// DHRI(계곡 돌발홍수 위험지수) 계산기입니다.
///
/// 수식: DHRI = 0.40·min(1, R/20) + 0.40·min(1, W/ALMWL) + 0.20·min(1, S/0.05)
/// 근거: valleyRisk_DHRI_위험도수식.pdf (2026-08-22)
nonisolated enum RiskIndexCalculator {

    /// 60분 누적 강우 임계값입니다. 단위는 mm입니다.
    static let rainfallThreshold: Double = 20
    /// 경사 상한입니다. (5%)
    static let slopeMaximum: Double = 0.05
    /// 경사 자료가 없을 때 쓰는 계곡 상수입니다. (PDF의 폴백값)
    static let valleySlopeConstant: Double = 0.8

    /// 상류 관측소 후보입니다.
    struct SlopeCandidate {
        let coordinate: GeoCoordinate
        let groundDatum: Double
    }

    /// 간소화 버전: 강우는 최근접 우량관측소 60분 누적, 경사항은 계곡 상수를 씁니다.
    static func simplified(
        rainfall60m: Double?,
        waterLevel: Double?,
        alertLevel: Double?
    ) -> Double {
        rainfallTerm(rainfall60m)
            + waterLevelTerm(waterLevel: waterLevel, alertLevel: alertLevel)
            + 0.20 * valleySlopeConstant
    }

    /// 풀버전: 상류 관측소 강우와 GDT 기반 종단경사를 씁니다. 경사 결측 시 상수로 폴백합니다.
    static func full(
        rainfall60mUpstream: Double?,
        waterLevel: Double?,
        alertLevel: Double?,
        slope: Double?
    ) -> Double {
        let slopeTerm = slope
            .map { 0.20 * min(1, max(0, $0) / slopeMaximum) }
            ?? 0.20 * valleySlopeConstant

        return rainfallTerm(rainfall60mUpstream)
            + waterLevelTerm(waterLevel: waterLevel, alertLevel: alertLevel)
            + slopeTerm
    }

    /// 하류 관측소보다 영점표고(GDT)가 높은 후보 중 최근접을 상류로 보고 종단경사를 구합니다.
    ///
    /// 상류 후보가 없으면 nil을 돌려주고, 호출부는 상수 폴백을 씁니다.
    static func upstreamSlope(
        downstreamCoordinate: GeoCoordinate,
        downstreamGroundDatum: Double,
        candidates: [SlopeCandidate]
    ) -> Double? {
        let upstream = candidates
            .filter { $0.groundDatum > downstreamGroundDatum }
            .map { candidate in
                (
                    candidate: candidate,
                    distanceKm: NearestStationFinder.distanceInKilometers(
                        from: downstreamCoordinate,
                        to: candidate.coordinate
                    )
                )
            }
            .filter { $0.distanceKm > 0 }
            .min { $0.distanceKm < $1.distanceKm }

        guard let upstream else { return nil }

        return (upstream.candidate.groundDatum - downstreamGroundDatum) / (upstream.distanceKm * 1000)
    }

    private static func rainfallTerm(_ rainfall: Double?) -> Double {
        guard let rainfall, rainfall > 0 else { return 0 }
        return 0.40 * min(1, rainfall / rainfallThreshold)
    }

    private static func waterLevelTerm(waterLevel: Double?, alertLevel: Double?) -> Double {
        guard let waterLevel, let alertLevel, alertLevel > 0 else { return 0 }
        return 0.40 * min(1, max(0, waterLevel) / alertLevel)
    }
}

/// DHRI 등급입니다. 표기는 예보성 어휘를 배제합니다. (기상법 제17조 대응)
nonisolated enum RiskGrade: String, Codable, Equatable, Hashable {
    case safe
    case caution
    case danger
    case severe

    init(dhri: Double, floodForecastActive: Bool = false) {
        if floodForecastActive {
            self = .severe
            return
        }

        switch dhri {
        case ..<0.25: self = .safe
        case ..<0.50: self = .caution
        case ..<0.75: self = .danger
        default: self = .severe
        }
    }

    var label: String {
        switch self {
        case .safe: "안전"
        case .caution: "주의"
        case .danger: "위험"
        case .severe: "매우 위험"
        }
    }

    /// 화면 배지에 쓰는 3단계 표기입니다. (Figma: 양호/보통/위험)
    var safetyLabel: String {
        switch self {
        case .safe: "양호"
        case .caution: "보통"
        case .danger, .severe: "위험"
        }
    }
}
