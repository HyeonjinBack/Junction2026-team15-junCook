//
//  RescueFacilityStore.swift
//  ValleyRisk
//

import Foundation

/// 인명구조함·위험표지판 표준데이터(공공데이터포털) 번들 스토어입니다.
///
/// 경상북도 레코드만 메모리에 올려 계곡 좌표 반경 매칭으로 시설 태그를 만듭니다.
nonisolated struct RescueFacilityStore {

    /// 시설 매칭 반경입니다. 단위는 km입니다.
    static let defaultRadiusKilometers: Double = 5

    private struct File: Decodable {
        let records: [Record]
    }

    private struct Record: Decodable {
        let category: String?
        let sido: String?
        let rawLatitude: String?
        let rawLongitude: String?

        enum CodingKeys: String, CodingKey {
            case category = "구분명"
            case sido = "시도명"
            case rawLatitude = "위도"
            case rawLongitude = "경도"
        }
    }

    private struct Facility {
        let category: String
        let coordinate: GeoCoordinate
    }

    private let facilities: [Facility]

    var facilityCount: Int { facilities.count }

    init(data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)

        // 시도 필터 대신 반경 매칭만 씁니다. 도 경계 계곡이 인접 도 시설을 놓치지 않게 합니다.
        facilities = file.records.compactMap { record in
            guard
                let category = record.category,
                let latitudeText = record.rawLatitude,
                let longitudeText = record.rawLongitude,
                let latitude = Double(latitudeText),
                let longitude = Double(longitudeText)
            else {
                return nil
            }

            return Facility(
                category: category,
                coordinate: GeoCoordinate(latitude: latitude, longitude: longitude)
            )
        }
    }

    static func loadFromBundle(
        resource: String = "RescueFacilities",
        bundle: Bundle = .main
    ) -> RescueFacilityStore? {
        guard
            let url = bundle.url(forResource: resource, withExtension: "json"),
            let data = try? Data(contentsOf: url)
        else {
            return nil
        }

        return try? RescueFacilityStore(data: data)
    }

    /// 좌표 반경 안에 있는 시설의 좌표 목록입니다. 상세 화면 지도 핀에 씁니다.
    ///
    /// category가 nil이면 종류를 가리지 않고 모두 돌려줍니다.
    func coordinates(
        near coordinate: GeoCoordinate,
        category: String? = "인명구조함",
        radiusKilometers: Double = RescueFacilityStore.defaultRadiusKilometers
    ) -> [GeoCoordinate] {
        facilities
            .filter { category == nil || $0.category == category }
            .filter {
                NearestStationFinder.distanceInKilometers(from: coordinate, to: $0.coordinate)
                    <= radiusKilometers
            }
            .map(\.coordinate)
    }

    /// 좌표 반경 안에 있는 시설 종류를 태그 문자열로 돌려줍니다. 구조함이 먼저 옵니다.
    func facilityTags(
        near coordinate: GeoCoordinate,
        radiusKilometers: Double = RescueFacilityStore.defaultRadiusKilometers
    ) -> [String] {
        var hasRescueBox = false
        var hasWarningSign = false

        for facility in facilities {
            let distance = NearestStationFinder.distanceInKilometers(
                from: coordinate,
                to: facility.coordinate
            )
            guard distance <= radiusKilometers else { continue }

            if facility.category == "인명구조함" {
                hasRescueBox = true
            } else if facility.category == "위험표지판" {
                hasWarningSign = true
            }
        }

        var tags: [String] = []
        if hasRescueBox { tags.append("인명 구조함") }
        if hasWarningSign { tags.append("위험 표지판") }
        return tags
    }
}
