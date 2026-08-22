//
//  KMAGridConverter.swift
//  ValleyRisk
//

import Foundation

/// 위경도를 기상청 동네예보 격자(nx, ny)로 변환합니다.
///
/// 기상청이 공개한 Lambert Conformal Conic 변환식을 그대로 옮긴 것입니다.
/// APIHub 좌표변환 API와 같은 결과를 내므로, 지점마다 네트워크를 타지 않아도 됩니다.
nonisolated enum KMAGridConverter {
    private static let earthRadius = 6371.00877
    private static let gridSpacing = 5.0
    private static let standardLatitude1 = 30.0
    private static let standardLatitude2 = 60.0
    private static let originLongitude = 126.0
    private static let originLatitude = 38.0
    private static let originGridX = 43.0
    private static let originGridY = 136.0

    static func grid(latitude: Double, longitude: Double) -> KMAGridPoint {
        let degreeToRadian = Double.pi / 180
        let scaledRadius = earthRadius / gridSpacing
        let standardRadian1 = standardLatitude1 * degreeToRadian
        let standardRadian2 = standardLatitude2 * degreeToRadian
        let originLongitudeRadian = originLongitude * degreeToRadian
        let originLatitudeRadian = originLatitude * degreeToRadian

        let coneRatio = log(cos(standardRadian1) / cos(standardRadian2)) / log(
            tan(.pi * 0.25 + standardRadian2 * 0.5) / tan(.pi * 0.25 + standardRadian1 * 0.5)
        )
        let scaleFactor = pow(tan(.pi * 0.25 + standardRadian1 * 0.5), coneRatio)
            * cos(standardRadian1) / coneRatio
        let originDistance = scaledRadius * scaleFactor
            / pow(tan(.pi * 0.25 + originLatitudeRadian * 0.5), coneRatio)
        let pointDistance = scaledRadius * scaleFactor
            / pow(tan(.pi * 0.25 + latitude * degreeToRadian * 0.5), coneRatio)

        var theta = longitude * degreeToRadian - originLongitudeRadian
        if theta > .pi { theta -= 2 * .pi }
        if theta < -.pi { theta += 2 * .pi }
        theta *= coneRatio

        return KMAGridPoint(
            gridX: Int(floor(pointDistance * sin(theta) + originGridX + 0.5)),
            gridY: Int(floor(originDistance - pointDistance * cos(theta) + originGridY + 0.5))
        )
    }

    static func grid(for coordinate: GeoCoordinate) -> KMAGridPoint {
        grid(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}

/// 동네예보 격자 좌표입니다. 1부터 시작합니다.
nonisolated struct KMAGridPoint: Equatable {
    let gridX: Int
    let gridY: Int
}
