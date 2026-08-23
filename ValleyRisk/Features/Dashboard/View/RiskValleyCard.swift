//
//  RiskValleyCard.swift
//  ValleyRisk
//

import SwiftUI

/// 계곡 하나를 요약하는 카드입니다. (Figma 235:4343 Home)
struct RiskValleyCard: View {
    let card: RiskValleyCardDisplay

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            Rectangle()
                .fill(Color.appGray200)
                .frame(height: 1)

            metricRows

            PredictionBox(text: card.predictionText)
        }
        .padding(16)
        .frame(width: 320)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            thumbnail

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    Text(card.name)
                        .font(.pretendard(.semiBold, size: 16))
                        .kerning(-0.4)
                        .foregroundStyle(.black)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    RiskBadge(text: card.riskLabel, color: card.riskGrade.badgeColor)
                }

                Text(card.address)
                    .font(.pretendard(.medium, size: 14))
                    .kerning(-0.35)
                    .foregroundStyle(Color.appGray500)
                    .lineLimit(1)
                    .padding(.top, 4)

                // 태그가 없어도 한 줄 높이를 유지해 이름·주소 위치를 고정합니다.
                HStack(spacing: 8) {
                    if card.facilityTags.isEmpty {
                        EmptyFacilityTag()
                    } else {
                        ForEach(card.facilityTags, id: \.self) { tag in
                            FacilityTag(text: tag)
                        }
                    }
                }
                .frame(height: 21, alignment: .leading)
                .padding(.top, 12)
            }
        }
    }

    private var thumbnail: some View {
        Group {
            if let imageURL = card.imageURL {
                CachedAsyncImage(url: imageURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    thumbnailPlaceholder
                }
            } else if let imageName = card.imageName {
                Image(imageName).resizable().scaledToFill()
            } else {
                thumbnailPlaceholder
            }
        }
        .frame(width: 81, height: 81)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var thumbnailPlaceholder: some View {
        ZStack {
            Color.appGray200
            Image(systemName: "photo")
                .font(.system(size: 22))
                .foregroundStyle(Color.appGray400)
        }
    }

    private var metricRows: some View {
        VStack(spacing: 12) {
            ForEach(card.metrics) { metric in
                HStack(spacing: 0) {
                    Text(metric.label)
                        .font(.pretendard(.medium, size: 16))
                        .foregroundStyle(Color.appGray500)

                    Spacer()

                    Text(metric.value)
                        .font(.pretendard(metric.label == "수위" ? .semiBold : .medium, size: 16))
                        .foregroundStyle(metric.label == "수위" ? Color.appBlue : Color.appGray700)

                    if let detail = metric.detail {
                        Text(detail)
                            .font(.pretendard(.medium, size: 16))
                            .foregroundStyle(Color.appGray700)
                    }
                }
                .kerning(-0.4)
            }
        }
    }
}

struct RiskBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.pretendard(.semiBold, size: 14))
            .kerning(-0.35)
            .foregroundStyle(.white)
            .frame(minHeight: 14 * 1.4)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(color, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// 시설이 하나도 없을 때 쓰는 회색 "없음" 태그입니다.
struct EmptyFacilityTag: View {
    var body: some View {
        Text("없음")
            .font(.pretendard(.semiBold, size: 12))
            .kerning(-0.3)
            .foregroundStyle(Color.appGray500)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(Color.appGray100, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

struct FacilityTag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.pretendard(.semiBold, size: 12))
            .kerning(-0.3)
            .foregroundStyle(Color.appBlue)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(Color.appBlue10, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

private struct PredictionBox: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image("PredictionIcon")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: 16, height: 16)
                .foregroundStyle(Color.appBlue)

            Text(text)
                .font(.pretendard(.medium, size: 14))
                .kerning(-0.35)
                .foregroundStyle(.black)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appBlue10, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.appBlue, lineWidth: 1.5)
        )
    }
}

extension RiskGrade {
    /// 등급별 배지 색입니다.
    var badgeColor: Color {
        switch self {
        case .safe: .appGreen
        case .caution: .appYellow
        case .danger, .severe: .appRed
        }
    }
}

#Preview {
    RiskValleyCard(card: DashboardMockData.riskValleys[0])
        .padding()
        .background(Color.appBg)
}
