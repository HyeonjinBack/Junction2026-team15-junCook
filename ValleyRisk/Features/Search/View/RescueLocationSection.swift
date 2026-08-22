//
//  RescueLocationSection.swift
//  ValleyRisk
//

import SwiftUI
import MapKit

/// 인명 구조함/구조인력 위치 섹션입니다. 좌표가 있으면 지도(기본 핀), 없으면 미보유 안내를 보여줍니다.
struct RescueLocationSection: View {
    let title: String
    let coordinates: [GeoCoordinate]

    private var hasData: Bool { !coordinates.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.pretendard(.semiBold, size: 18))
                    .foregroundStyle(Color.appGray600)

                Spacer()

                statusBadge
            }

            if hasData {
                map
            } else {
                emptyBar
            }
        }
    }

    private var statusBadge: some View {
        Text(hasData ? "보유" : "미보유")
            .font(.pretendard(.semiBold, size: 12))
            .kerning(-0.3)
            .foregroundStyle(hasData ? .white : Color.appGray600)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(
                hasData ? Color.appBlue : Color.appGray100,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
    }

    private var map: some View {
        Map(initialPosition: .region(region)) {
            ForEach(Array(coordinates.enumerated()), id: \.offset) { _, coordinate in
                Marker(
                    "",
                    coordinate: CLLocationCoordinate2D(
                        latitude: coordinate.latitude,
                        longitude: coordinate.longitude
                    )
                )
            }
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var emptyBar: some View {
        Text("일치하는 데이터가 없습니다")
            .font(.pretendard(.medium, size: 14))
            .foregroundStyle(Color.appGray500)
            .frame(maxWidth: .infinity)
            .frame(height: 47)
            .background(Color.appGray100, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private var region: MKCoordinateRegion {
        let latitudes = coordinates.map(\.latitude)
        let longitudes = coordinates.map(\.longitude)
        let center = CLLocationCoordinate2D(
            latitude: latitudes.reduce(0, +) / Double(max(latitudes.count, 1)),
            longitude: longitudes.reduce(0, +) / Double(max(longitudes.count, 1))
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((latitudes.max() ?? 0) - (latitudes.min() ?? 0), 0.01) * 2,
            longitudeDelta: max((longitudes.max() ?? 0) - (longitudes.min() ?? 0), 0.01) * 2
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}

#Preview {
    VStack(spacing: 30) {
        RescueLocationSection(
            title: "인명 구조함 위치",
            coordinates: [GeoCoordinate(latitude: 36.9856, longitude: 128.9656)]
        )
        RescueLocationSection(title: "인명 구조인력 위치", coordinates: [])
    }
    .padding(24)
}
