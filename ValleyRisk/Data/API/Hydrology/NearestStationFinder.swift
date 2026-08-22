//
//  NearestStationFinder.swift
//  ValleyRisk
//

import Foundation

/// 위도·경도 한 쌍입니다.
nonisolated struct GeoCoordinate: Equatable, Hashable, Codable {
    let latitude: Double
    let longitude: Double
}

/// 좌표를 가진 수문 관측소입니다.
nonisolated protocol HydrologyStation {
    var code: String { get }
    var name: String? { get }
    var address: String? { get }
    var coordinate: GeoCoordinate? { get }
}

extension HydrologyStation {
    /// 경상북도에 속한 관측소인지 여부입니다.
    var isGyeongbuk: Bool {
        guard let address else { return false }
        return address.contains("경상북도") || address.contains("경북")
    }
}

/// 계곡 좌표에서 가장 가까운 관측소를 찾습니다.
nonisolated enum NearestStationFinder {
    /// 기본 허용 반경입니다. 경상북도 계곡은 모두 20km 안에 관측소가 있습니다.
    static let defaultMaximumDistance: Double = 30

    /// 두 좌표 사이의 대권 거리를 km 단위로 계산합니다.
    static func distanceInKilometers(from origin: GeoCoordinate, to destination: GeoCoordinate) -> Double {
        let earthRadius: Double = 6371

        let originLatitude = origin.latitude * .pi / 180
        let destinationLatitude = destination.latitude * .pi / 180
        let latitudeDelta = (destination.latitude - origin.latitude) * .pi / 180
        let longitudeDelta = (destination.longitude - origin.longitude) * .pi / 180

        let haversine = sin(latitudeDelta / 2) * sin(latitudeDelta / 2)
            + cos(originLatitude) * cos(destinationLatitude)
            * sin(longitudeDelta / 2) * sin(longitudeDelta / 2)

        return 2 * earthRadius * asin(min(1, sqrt(haversine)))
    }

    /// 허용 반경 안에서 가장 가까운 관측소와 거리(km)를 반환합니다.
    ///
    /// 좌표가 없는 관측소는 후보에서 제외합니다.
    static func nearest<Station: HydrologyStation>(
        to coordinate: GeoCoordinate,
        in stations: [Station],
        maximumDistance: Double = defaultMaximumDistance
    ) -> (station: Station, distance: Double)? {
        stations
            .compactMap { station -> (station: Station, distance: Double)? in
                guard let stationCoordinate = station.coordinate else { return nil }
                return (station, distanceInKilometers(from: coordinate, to: stationCoordinate))
            }
            .filter { $0.distance <= maximumDistance }
            .min { $0.distance < $1.distance }
    }
}
