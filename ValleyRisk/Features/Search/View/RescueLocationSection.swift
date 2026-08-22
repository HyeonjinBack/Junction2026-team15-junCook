//
//  RescueLocationSection.swift
//  ValleyRisk
//

import SwiftUI
import MapKit

/// 시설 위치 지도 섹션입니다. (Figma 235:5327)
///
/// 좌표가 있으면 지도(기본 핀)와 확대 버튼을, 없으면 "없음" 바를 보여줍니다.
struct RescueLocationSection: View {
    let title: String
    let coordinates: [GeoCoordinate]

    @State private var isExpanded = false

    private var hasData: Bool { !coordinates.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.pretendard(.semiBold, size: 20))
                .kerning(-0.5)
                .foregroundStyle(.black)

            if hasData {
                map(height: 208, interactive: false)
                    .overlay(alignment: .topTrailing) {
                        Button {
                            isExpanded = true
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(.black)
                                .frame(width: 50, height: 50)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .padding(16)
                    }
            } else {
                Text("없음")
                    .font(.pretendard(.medium, size: 14))
                    .foregroundStyle(Color.appGray500)
                    .frame(maxWidth: .infinity)
                    .frame(height: 47)
                    .background(Color.appGray100, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
        }
        .sheet(isPresented: $isExpanded) {
            expandedMap
        }
    }

    private func map(height: CGFloat, interactive: Bool) -> some View {
        Map(initialPosition: .region(region)) {
            UserAnnotation()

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
        .allowsHitTesting(interactive)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    /// 확대 버튼으로 여는 바텀 시트 지도입니다. 내 위치도 함께 표시합니다.
    private var expandedMap: some View {
        NavigationStack {
            Map(initialPosition: .region(region)) {
                UserAnnotation()

                ForEach(Array(coordinates.enumerated()), id: \.offset) { _, coordinate in
                    Marker(
                        title,
                        coordinate: CLLocationCoordinate2D(
                            latitude: coordinate.latitude,
                            longitude: coordinate.longitude
                        )
                    )
                }
            }
            .mapControls {
                MapUserLocationButton()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") { isExpanded = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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
            title: "인명 구조함",
            coordinates: [GeoCoordinate(latitude: 36.9856, longitude: 128.9656)]
        )
        RescueLocationSection(title: "구조 인력", coordinates: [])
    }
    .padding(24)
}
