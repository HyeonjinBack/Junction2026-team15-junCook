//
//  WaterPlayResponseDTO.swift
//  ValleyRisk
//

import Foundation

/// EPSG:3857(웹 메르카토르) 좌표를 위경도로 바꿉니다.
///
/// 생활안전지도는 지도 좌표계 그대로 내려주기 때문에 변환이 필요합니다.
nonisolated enum WebMercatorConverter {
    private static let earthHalfCircumference = 20_037_508.34

    static func coordinate(x: Double, y: Double) -> GeoCoordinate {
        let longitude = x / earthHalfCircumference * 180
        let scaledLatitude = y / earthHalfCircumference * 180
        let latitude = 180 / Double.pi
            * (2 * atan(exp(scaledLatitude * .pi / 180)) - .pi / 2)

        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }
}

nonisolated struct WaterPlayResponseDTO: Decodable {
    let totalCount: Int
    let result: [WaterPlayAreaDTO]
}

/// 물놀이관리지역 한 지점입니다.
///
/// 캐시 파일에 그대로 저장했다가 다시 읽어야 해서 `Encodable`도 함께 채택합니다.
/// `CodingKeys`가 서버 응답 키와 같으므로, 저장한 파일도 서버 응답과 같은 모양이 됩니다.
nonisolated struct WaterPlayAreaDTO: Codable, Equatable {
    let id: Int
    let name: String
    /// `일반지역` 또는 `위험지역`입니다.
    let management: String?
    /// `계곡`, `산간계곡`, `하천` 등입니다.
    let placeType: String?
    let address: String?
    private let rawAverageDepth: String?
    private let rawMaximumDepth: String?
    private let x: Double?
    private let y: Double?

    /// 이 지점의 평균 수심입니다. 단위는 m입니다.
    var averageDepth: Double? {
        Self.depth(from: rawAverageDepth)
    }

    /// 이 지점의 최대 수심입니다. 단위는 m입니다.
    var maximumDepth: Double? {
        Self.depth(from: rawMaximumDepth)
    }

    var isDangerZone: Bool {
        management == "위험지역"
    }

    var coordinate: GeoCoordinate? {
        guard let x, let y else { return nil }
        return WebMercatorConverter.coordinate(x: x, y: y)
    }

    private static func depth(from value: String?) -> Double? {
        guard let value else { return nil }

        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedValue.isEmpty else { return nil }

        return Double(trimmedValue)
    }

    private enum CodingKeys: String, CodingKey {
        case id = "OBJT_ID"
        case name = "PLC_NM"
        case management = "MANAGEMENT"
        case placeType = "PLC_TYPE"
        case address = "ADRES"
        case rawAverageDepth = "WATER_AVG"
        case rawMaximumDepth = "WATER_DEEP"
        case x = "X"
        case y = "Y"
    }
}
