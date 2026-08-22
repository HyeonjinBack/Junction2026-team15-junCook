//
//  ValleyDetailView.swift
//  ValleyRisk
//

import SwiftUI

/// 계곡 상세 화면입니다. (Figma Card detail 185:1591)
struct ValleyDetailView: View {
    let detail: ValleyDetailDisplay

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                hero

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(detail.name)
                            .font(.pretendard(.bold, size: 30))
                            .foregroundStyle(.black)

                        Text(detail.address)
                            .font(.pretendard(.medium, size: 18))
                            .kerning(-0.45)
                            .foregroundStyle(Color.appGray500)
                    }

                    Spacer(minLength: 8)

                    Text(detail.riskGrade.safetyLabel)
                        .font(.pretendard(.semiBold, size: 16))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(detail.riskGrade.badgeColor, in: Capsule())
                }
                .padding(.horizontal, 24)
                .padding(.top, 30)

                metricRows
                    .padding(.horizontal, 24)
                    .padding(.top, 24)

                Rectangle()
                    .fill(Color.appGray100)
                    .frame(height: 8)
                    .padding(.top, 28)

                RescueLocationSection(
                    title: "인명 구조함 위치",
                    coordinates: detail.rescueBoxCoordinates
                )
                .padding(.horizontal, 24)
                .padding(.top, 30)

                RescueLocationSection(
                    title: "인명 구조인력 위치",
                    coordinates: detail.rescuerCoordinates
                )
                .padding(.horizontal, 24)
                .padding(.top, 30)
            }
            .padding(.bottom, 40)
        }
        .ignoresSafeArea(edges: .top)
        .toolbar(.hidden, for: .tabBar)
        .background(Color.white)
    }

    /// 위로 당기면 빈 공간 대신 사진이 늘어나는 스트레치 헤더입니다.
    private var hero: some View {
        GeometryReader { geometry in
            let stretch = max(0, geometry.frame(in: .global).minY)

            heroContent
                .frame(width: geometry.size.width, height: 254 + stretch)
                .clipShape(
                    UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24, style: .continuous)
                )
                .offset(y: -stretch)
        }
        .frame(height: 254)
    }

    private var heroContent: some View {
        Group {
            if let imageURL = detail.heroImageURL {
                AsyncImage(url: imageURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    heroPlaceholder
                }
            } else if let imageName = detail.heroImageName {
                Image(imageName).resizable().scaledToFill()
            } else {
                heroPlaceholder
            }
        }
        .clipped()
    }

    private var heroPlaceholder: some View {
        ZStack {
            Color.appGray200
            Image(systemName: "photo")
                .font(.system(size: 40))
                .foregroundStyle(Color.appGray400)
        }
    }

    private var metricRows: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(detail.metrics) { metric in
                HStack(spacing: 12) {
                    Text(metric.label)
                        .font(.pretendard(.medium, size: 16))
                        .foregroundStyle(Color.appGray500)

                    HStack(spacing: 0) {
                        Text(metric.value)
                            .font(.pretendard(.semiBold, size: 16))
                            .foregroundStyle(metric.label == "수위" ? Color.appBlue : Color.appGray700)

                        if let detailText = metric.detail {
                            Text(detailText)
                                .font(.pretendard(.medium, size: 16))
                        }
                    }
                    .foregroundStyle(Color.appGray700)
                }
                .kerning(-0.4)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ValleyDetailView(detail: SearchMockData.detail(for: SearchMockData.items[0]))
    }
}
