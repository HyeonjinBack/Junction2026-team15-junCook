//
//  HydrologyResponseDTO.swift
//  ValleyRisk
//

import Foundation

/// 한강홍수통제소 API가 본문으로 돌려주는 오류입니다.
nonisolated enum HydrologyAPIError: Error, Equatable {
    /// 인증 실패나 자료 없음 외의 오류입니다.
    case requestFailed(code: String, message: String)
}

/// 한강홍수통제소가 본문으로 내려주는 응답 코드입니다.
nonisolated private enum ResponseCode {
    /// 검색된 자료가 없습니다. 오류가 아닙니다.
    static let noData = "990"
    /// 인증에 실패했습니다.
    static let authenticationFailed = "940"
}

/// 한강홍수통제소 응답 봉투입니다.
///
/// 이 API는 인증 실패와 자료 없음도 HTTP 200으로 내려주고, 본문의 `code`로만 구분할 수 있습니다.
/// 성공 응답에는 `code`가 없고 `content`만 들어 있습니다.
nonisolated struct HydrologyResponseDTO<Content: Decodable>: Decodable {
    let code: String?
    let message: String?
    /// `content` 배열에는 null 원소가 섞여 내려올 수 있습니다.
    let content: [Content?]?

    /// 응답 코드를 판정한 뒤 유효한 항목만 돌려줍니다.
    ///
    /// - `content`가 있으면 null을 걸러 반환합니다.
    /// - `990`(검색된 자료 없음)은 정상이므로 빈 배열입니다.
    /// - `940`(인증 실패)은 `NetworkError.invalidAPIKey`입니다.
    var items: [Content] {
        get throws {
            if let content {
                return content.compactMap { $0 }
            }

            guard let code else { return [] }

            switch code {
            case ResponseCode.noData:
                return []
            case ResponseCode.authenticationFailed:
                throw NetworkError.invalidAPIKey
            default:
                throw HydrologyAPIError.requestFailed(code: code, message: message ?? "")
            }
        }
    }
}

// MARK: - 값 파싱

/// 제원의 도-분-초 좌표 문자열을 십진도로 바꿉니다.
nonisolated enum HydrologyCoordinateParser {
    /// `"129-02-39"` 형식을 십진도로 변환합니다.
    ///
    /// 위도 값은 끝에 공백이 붙어 내려오고, 초가 `60`인 값도 실제로 존재합니다.
    static func degrees(from value: String?) -> Double? {
        guard let value else { return nil }

        let components = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "-")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard components.count >= 3,
              let degree = Double(components[0]),
              let minute = Double(components[1]),
              let second = Double(components[2])
        else {
            return nil
        }

        return degree + minute / 60 + second / 3600
    }
}

nonisolated private enum HydrologyValueParser {
    /// 측정값 문자열을 실수로 바꿉니다. 공백은 값 없음입니다.
    static func measurement(from value: String?) -> Double? {
        guard let value else { return nil }

        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedValue.isEmpty else { return nil }

        return Double(trimmedValue)
    }

    /// 기준수위 문자열을 실수로 바꿉니다. 공백과 `0`은 미설정입니다.
    static func warningLevel(from value: String?) -> Double? {
        guard let level = measurement(from: value), level > 0 else { return nil }
        return level
    }
}

// MARK: - 관측 자료

/// 10분 단위 수위 관측값입니다.
nonisolated struct WaterLevelObservationDTO: Decodable, Equatable {
    let stationCode: String
    let observedAt: String
    private let rawWaterLevel: String?
    private let rawFlowRate: String?

    /// 수위입니다. 단위는 m입니다.
    var waterLevel: Double? {
        HydrologyValueParser.measurement(from: rawWaterLevel)
    }

    /// 유량입니다. 단위는 ㎥/s입니다.
    var flowRate: Double? {
        HydrologyValueParser.measurement(from: rawFlowRate)
    }

    private enum CodingKeys: String, CodingKey {
        case stationCode = "wlobscd"
        case observedAt = "ymdhm"
        case rawWaterLevel = "wl"
        case rawFlowRate = "fw"
    }
}

/// 10분 단위 강수량 관측값입니다.
nonisolated struct RainfallObservationDTO: Decodable, Equatable {
    let stationCode: String
    let observedAt: String
    private let rawRainfall: String?

    /// 10분 강수량입니다. 단위는 mm입니다.
    var rainfall: Double? {
        HydrologyValueParser.measurement(from: rawRainfall)
    }

    private enum CodingKeys: String, CodingKey {
        case stationCode = "rfobscd"
        case observedAt = "ymdhm"
        case rawRainfall = "rf"
    }
}

/// 10분 단위 댐 관측값입니다.
nonisolated struct DamObservationDTO: Decodable, Equatable {
    let stationCode: String
    let observedAt: String
    private let rawStorageWaterLevel: String?
    private let rawInflow: String?
    private let rawStorageVolume: String?
    private let rawTotalOutflow: String?

    /// 저수위입니다. 단위는 EL.m입니다.
    var storageWaterLevel: Double? {
        HydrologyValueParser.measurement(from: rawStorageWaterLevel)
    }

    /// 유입량입니다. 단위는 ㎥/s입니다.
    var inflow: Double? {
        HydrologyValueParser.measurement(from: rawInflow)
    }

    /// 저수량입니다. 단위는 백만㎥입니다.
    var storageVolume: Double? {
        HydrologyValueParser.measurement(from: rawStorageVolume)
    }

    /// 총 방류량입니다. 단위는 ㎥/s입니다.
    var totalOutflow: Double? {
        HydrologyValueParser.measurement(from: rawTotalOutflow)
    }

    private enum CodingKeys: String, CodingKey {
        case stationCode = "dmobscd"
        case observedAt = "ymdhm"
        case rawStorageWaterLevel = "swl"
        case rawInflow = "inf"
        case rawStorageVolume = "sfw"
        case rawTotalOutflow = "tototf"
    }
}

/// 10분 단위 보 관측값입니다.
nonisolated struct BoObservationDTO: Decodable, Equatable {
    let stationCode: String
    let observedAt: String
    private let rawUpstreamWaterLevel: String?
    private let rawDownstreamWaterLevel: String?
    private let rawInflow: String?
    private let rawTotalOutflow: String?

    /// 상류 수위입니다. 단위는 EL.m입니다.
    var upstreamWaterLevel: Double? {
        HydrologyValueParser.measurement(from: rawUpstreamWaterLevel)
    }

    /// 하류 수위입니다. 단위는 EL.m입니다.
    var downstreamWaterLevel: Double? {
        HydrologyValueParser.measurement(from: rawDownstreamWaterLevel)
    }

    /// 유입량입니다. 단위는 ㎥/s입니다.
    var inflow: Double? {
        HydrologyValueParser.measurement(from: rawInflow)
    }

    /// 총 방류량입니다. 단위는 ㎥/s입니다.
    var totalOutflow: Double? {
        HydrologyValueParser.measurement(from: rawTotalOutflow)
    }

    private enum CodingKeys: String, CodingKey {
        case stationCode = "boobscd"
        case observedAt = "ymdhm"
        case rawUpstreamWaterLevel = "swl"
        case rawDownstreamWaterLevel = "owl"
        case rawInflow = "inf"
        case rawTotalOutflow = "tototf"
    }
}

/// 홍수예보 발령 정보입니다.
///
/// 발령이 없는 동안에는 API가 `990`만 돌려주므로, 필드 구성은 과거 발령일을 지정해
/// 조회한 응답(2026-07-19 경상북도)에서 확인했습니다.
/// 그래도 스키마를 고정하지 않고 내려온 필드를 그대로 담아 둡니다.
/// 발령이 드물어 형식이 바뀌어도 알아채기 어렵기 때문입니다.
nonisolated struct FloodForecastDTO: Decodable, Equatable {
    let fields: [String: String]

    /// 관측소 코드입니다. 수위관측소 제원의 `wlobscd`와 같은 체계입니다.
    var stationCode: String? {
        value(for: "sttnm")
    }

    var stationName: String? {
        value(for: "obsnm")
    }

    /// 하천명입니다.
    var riverName: String? {
        value(for: "rvrnm")
    }

    /// `홍수주의보 발령`, `홍수경보 해제` 같은 예보 종류입니다.
    var kind: String? {
        value(for: "kind")
    }

    /// 발표일시입니다. `yyyyMMddHHmm` 형식입니다.
    var announcedAt: String? {
        value(for: "ancdt")
    }

    /// 수위 도달 예상일시입니다. `yyyyMMddHHmm` 형식입니다.
    var forecastAt: String? {
        value(for: "fctdt")
    }

    /// 값이 비어 있는 필드가 흔해 빈 문자열은 값 없음으로 봅니다.
    private func value(for key: String) -> String? {
        guard let value = fields[key], !value.isEmpty else { return nil }
        return value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)

        fields = container.allKeys.reduce(into: [String: String]()) { result, key in
            guard key.stringValue != "links" else { return }

            if let value = try? container.decode(String.self, forKey: key) {
                result[key.stringValue] = value.trimmingCharacters(in: .whitespacesAndNewlines)
            } else if let value = try? container.decode(Int.self, forKey: key) {
                result[key.stringValue] = String(value)
            } else if let value = try? container.decode(Double.self, forKey: key) {
                result[key.stringValue] = String(value)
            }
        }
    }

    /// 로그 출력용 요약입니다.
    var summary: String {
        fields
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
    }

    private struct DynamicCodingKey: CodingKey {
        let stringValue: String
        let intValue: Int? = nil

        init?(stringValue: String) {
            self.stringValue = stringValue
        }

        init?(intValue: Int) {
            return nil
        }
    }
}

// MARK: - 관측소 제원

/// 수위관측소 제원입니다.
nonisolated struct WaterLevelStationDTO: Decodable, Equatable, HydrologyStation {
    let code: String
    let name: String?
    let address: String?
    let agencyName: String?
    private let rawLongitude: String?
    private let rawLatitude: String?
    private let rawAttentionLevel: String?
    private let rawWarningLevel: String?
    private let rawAlertLevel: String?
    private let rawSeriousLevel: String?
    private let rawPlannedFloodLevel: String?
    private let rawGroundDatum: String?

    var coordinate: GeoCoordinate? {
        guard
            let latitude = HydrologyCoordinateParser.degrees(from: rawLatitude),
            let longitude = HydrologyCoordinateParser.degrees(from: rawLongitude)
        else {
            return nil
        }

        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }

    /// 주의 수위입니다. 단위는 m입니다.
    var attentionLevel: Double? {
        HydrologyValueParser.warningLevel(from: rawAttentionLevel)
    }

    /// 경계 수위입니다. 단위는 m입니다.
    var warningLevel: Double? {
        HydrologyValueParser.warningLevel(from: rawWarningLevel)
    }

    /// 경보 수위입니다. 단위는 m입니다.
    var alertLevel: Double? {
        HydrologyValueParser.warningLevel(from: rawAlertLevel)
    }

    /// 심각 수위입니다. 단위는 m입니다.
    var seriousLevel: Double? {
        HydrologyValueParser.warningLevel(from: rawSeriousLevel)
    }

    /// 계획홍수위입니다. 단위는 m입니다.
    var plannedFloodLevel: Double? {
        HydrologyValueParser.warningLevel(from: rawPlannedFloodLevel)
    }

    /// 영점표고(EL.m)입니다. 상류 판별과 경사 계산에 씁니다.
    var groundDatum: Double? {
        HydrologyValueParser.measurement(from: rawGroundDatum)
    }

    /// 위험도 판정에 쓸 기준수위가 하나라도 있는지 여부입니다.
    var hasWarningLevels: Bool {
        attentionLevel != nil || warningLevel != nil || alertLevel != nil || seriousLevel != nil
    }

    private enum CodingKeys: String, CodingKey {
        case code = "wlobscd"
        case name = "obsnm"
        case address = "addr"
        case agencyName = "agcnm"
        case rawLongitude = "lon"
        case rawLatitude = "lat"
        case rawAttentionLevel = "attwl"
        case rawWarningLevel = "wrnwl"
        case rawAlertLevel = "almwl"
        case rawSeriousLevel = "srswl"
        case rawPlannedFloodLevel = "pfh"
        case rawGroundDatum = "gdt"
    }
}

/// 우량관측소 제원입니다.
nonisolated struct RainfallStationDTO: Decodable, Equatable, HydrologyStation {
    let code: String
    let name: String?
    let address: String?
    let agencyName: String?
    private let rawLongitude: String?
    private let rawLatitude: String?

    var coordinate: GeoCoordinate? {
        guard
            let latitude = HydrologyCoordinateParser.degrees(from: rawLatitude),
            let longitude = HydrologyCoordinateParser.degrees(from: rawLongitude)
        else {
            return nil
        }

        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }

    private enum CodingKeys: String, CodingKey {
        case code = "rfobscd"
        case name = "obsnm"
        case address = "addr"
        case agencyName = "agcnm"
        case rawLongitude = "lon"
        case rawLatitude = "lat"
    }
}

/// 댐 제원입니다.
nonisolated struct DamStationDTO: Decodable, Equatable, HydrologyStation {
    let code: String
    let name: String?
    let address: String?
    let agencyName: String?
    private let rawLongitude: String?
    private let rawLatitude: String?
    private let rawPlannedFloodLevel: String?
    private let rawFloodLimitWaterLevel: String?

    var coordinate: GeoCoordinate? {
        guard
            let latitude = HydrologyCoordinateParser.degrees(from: rawLatitude),
            let longitude = HydrologyCoordinateParser.degrees(from: rawLongitude)
        else {
            return nil
        }

        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }

    /// 계획홍수위입니다. 단위는 EL.m입니다.
    var plannedFloodLevel: Double? {
        HydrologyValueParser.warningLevel(from: rawPlannedFloodLevel)
    }

    /// 홍수기 제한수위입니다. 단위는 EL.m입니다.
    var floodLimitWaterLevel: Double? {
        HydrologyValueParser.warningLevel(from: rawFloodLimitWaterLevel)
    }

    private enum CodingKeys: String, CodingKey {
        case code = "dmobscd"
        case name = "obsnm"
        case address = "addr"
        case agencyName = "agcnm"
        case rawLongitude = "lon"
        case rawLatitude = "lat"
        case rawPlannedFloodLevel = "pfh"
        case rawFloodLimitWaterLevel = "fldlmtwl"
    }
}
