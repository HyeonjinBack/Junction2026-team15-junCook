//
//  ValleyDetailView.swift
//  ValleyRisk
//

import SwiftUI

/// 계곡 상세 화면입니다. (Figma Card detail 235:5327)
struct ValleyDetailView: View {
    let detail: ValleyDetailDisplay

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                hero

                titleBlock
                    .padding(.horizontal, 24)
                    .padding(.top, 24)

                tagRow
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                Text("수심·기상 정보")
                    .font(.pretendard(.semiBold, size: 20))
                    .kerning(-0.5)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 24)
                    .padding(.top, 40)

                metricRows
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                noticeBox
                    .padding(.horizontal, 16)
                    .padding(.top, 28)

                // 데이터가 있는 시설만 타이틀+지도를 그리고, 없으면 섹션을 통째로 숨깁니다.
                if !detail.rescueBoxCoordinates.isEmpty {
                    RescueLocationSection(
                        title: "인명 구조함",
                        coordinates: detail.rescueBoxCoordinates
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 40)
                }

                if !detail.rescuerCoordinates.isEmpty {
                    RescueLocationSection(
                        title: "구조 인력",
                        coordinates: detail.rescuerCoordinates
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 36)
                }
            }
            .padding(.bottom, 110)
        }
        .ignoresSafeArea(edges: .top)
        .background(Color.white)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .topLeading) {
            backButton
                .padding(.leading, 24)
                .padding(.top, 8)
        }
    }

    private var backButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.black)
                .frame(width: 50, height: 50)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
    }

    /// 위로 당기면 빈 공간 대신 사진이 늘어나는 스트레치 헤더입니다.
    private var hero: some View {
        GeometryReader { geometry in
            let stretch = max(0, geometry.frame(in: .global).minY)

            heroContent
                .frame(width: geometry.size.width, height: 240 + stretch)
                .clipped()
                .offset(y: -stretch)
        }
        .frame(height: 240)
    }

    private var heroContent: some View {
        Group {
            if let imageURL = detail.heroImageURL {
                CachedAsyncImage(url: imageURL) { image in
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

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            // 이름은 말줄임 없이 전부 표시합니다. 배지는 HStack이 폭을 먼저 확보해
            // 이름이 길어도 겹치지 않고, top 정렬로 첫 줄 옆에 고정됩니다.
            HStack(alignment: .top, spacing: 8) {
                Text(detail.name)
                    .font(.pretendard(.semiBold, size: 28))
                    .kerning(-0.7)
                    .foregroundStyle(.black)
                    .fixedSize(horizontal: false, vertical: true)

                RiskBadge(text: detail.riskGrade.safetyLabel, color: detail.riskGrade.badgeColor)
                    .padding(.top, 8)
            }

            Text(detail.address)
                .font(.pretendard(.medium, size: 16))
                .kerning(-0.4)
                .foregroundStyle(Color.appGray500)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 시설 태그 줄입니다. 하나도 없으면 "없음"으로 표기합니다.
    private var tagRow: some View {
        HStack(spacing: 8) {
            if detail.facilityTags.isEmpty {
                detailTag("없음", foreground: Color.appGray500, background: Color.appGray100)
            } else {
                ForEach(detail.facilityTags, id: \.self) { tag in
                    detailTag(tag, foreground: .appBlue, background: .appBlue10)
                }
            }
        }
    }

    private func detailTag(_ text: String, foreground: Color, background: Color) -> some View {
        Text(text)
            .font(.pretendard(.semiBold, size: 14))
            .kerning(-0.35)
            .foregroundStyle(foreground)
            .frame(minHeight: 14 * 1.4)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var metricRows: some View {
        VStack(spacing: 12) {
            ForEach(detail.metrics) { metric in
                HStack(spacing: 0) {
                    Text(metric.label)
                        .font(.pretendard(.medium, size: 16))
                        .foregroundStyle(Color.appGray500)

                    Spacer()

                    Text(metric.value)
                        .font(.pretendard(metric.label == "수위" ? .semiBold : .medium, size: 16))
                        .foregroundStyle(metric.label == "수위" ? Color.appBlue : Color.appGray700)

                    if let detailText = metric.detail {
                        Text(detailText)
                            .font(.pretendard(.medium, size: 16))
                            .foregroundStyle(Color.appGray700)
                    }
                }
                .kerning(-0.4)
            }
        }
    }

    private var noticeBox: some View {
        HStack(spacing: 8) {
            Image("PredictionIcon")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(Color.appBlue)

            Text(detail.noticeText)
                .font(.pretendard(.medium, size: 16))
                .kerning(-0.4)
                .foregroundStyle(.black)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appBlue10, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.appBlue, lineWidth: 1)
        )
    }
}

#Preview {
    NavigationStack {
        ValleyDetailView(detail: SearchMockData.detail(for: SearchMockData.items[0]))
    }
}
