//
//  LocationProvider.swift
//  ValleyRisk
//

import Combine
import CoreLocation
import Foundation

/// 현재 위치를 한 번 받아오는 공급자입니다. 홈 카드의 "내 근처 계곡" 정렬에 씁니다.
///
/// 추적이 필요 없어 requestLocation() 1회 조회만 사용합니다. 권한 거부·실패 시
/// coordinate가 nil로 남고, 호출부는 위험도순 정렬로 폴백합니다.
@MainActor
final class LocationProvider: NSObject, ObservableObject {
    @Published private(set) var coordinate: GeoCoordinate?

    private let manager = CLLocationManager()
    /// 시뮬레이터 등에서 첫 조회가 kCLErrorDomain 0으로 실패하는 경우가 있어 몇 번 재시도합니다.
    private var retryCount = 0
    private static let maximumRetryCount = 3

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// 권한을 요청하고 위치를 1회 조회합니다. 이미 좌표가 있으면 다시 요청하지 않습니다.
    func request() {
        guard coordinate == nil else { return }

        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break
        }
    }
}

extension LocationProvider: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { return }

        Task { @MainActor in
            self.manager.requestLocation()
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        guard let location = locations.last else { return }

        let coordinate = GeoCoordinate(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        Task { @MainActor in
            self.coordinate = coordinate
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("[위치] 조회 실패: \(error.localizedDescription)")

        Task { @MainActor in
            guard self.coordinate == nil, self.retryCount < Self.maximumRetryCount else { return }
            self.retryCount += 1

            try? await Task.sleep(for: .seconds(2))
            self.manager.requestLocation()
        }
    }
}
