//
//  RiskValleyCard.swift
//  ValleyRisk
//

import SwiftUI

/// 위험 계곡 하나를 요약하는 카드입니다. (Figma 330x322)
struct RiskValleyCard: View {
    let card: RiskValleyCardDisplay

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            Rectangle()
                .fill(Color.appGray200)
                .frame(height: 1)
                .padding(.horizontal, -12)
                .padding(.top, 16)

            metricRows
                .padding(.top, 16)

            Spacer(minLength: 0)

            PredictionBox(text: card.predictionText)
        }
        .padding(16)
        .frame(width: 330, height: 322)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            thumbnail

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text(card.name)
                        .font(.pretendard(.semiBold, size: 18))
                        .kerning(-0.45)
                        .foregroundStyle(.black)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    RiskBadge(text: card.riskLabel, color: card.riskGrade.badgeColor)
                }

                Text(card.address)
                    .font(.pretendard(.medium, size: 14))
                    .kerning(-0.35)
                    .foregroundStyle(Color.appGray500)
                    .lineLimit(1)
                    .padding(.top, 6)

                HStack(spacing: 8) {
                    ForEach(card.facilityTags, id: \.self) { tag in
                        FacilityTag(text: tag)
                    }
                }
                .padding(.top, 12)
            }
        }
    }

    private var thumbnail: some View {
        Group {
            if let imageURL = card.imageURL {
                AsyncImage(url: imageURL) { image in
                    image
                        .resizable()
                        .scaledToFill()
                } placeholder: {
                    thumbnailPlaceholder
                }
            } else if let imageName = card.imageName {
                Image(imageName)
                    .resizable()
                    .scaledToFill()
            } else {
                thumbnailPlaceholder
            }
        }
        .frame(width: 82, height: 82)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var thumbnailPlaceholder: some View {
        ZStack {
            Color.appGray200
            Image(systemName: "photo")
                .font(.system(size: 24))
                .foregroundStyle(Color.appGray400)
        }
    }

    private var metricRows: some View {
        VStack(spacing: 14) {
            ForEach(card.metrics) { metric in
                HStack(spacing: 0) {
                    Text(metric.label)
                        .font(.pretendard(.medium, size: 16))
                        .foregroundStyle(Color.appGray500)

                    Spacer()

                    Text(metric.value)
                        .font(.pretendard(.semiBold, size: 16))
                        .foregroundStyle(Color.appGray700)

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

private struct RiskBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.pretendard(.semiBold, size: 14))
            .kerning(-0.35)
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(color, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

extension RiskGrade {
    /// 등급별 배지 색입니다.
    var badgeColor: Color {
        switch self {
        case .safe: .appGreen
        case .caution: .appOrange
        case .danger, .severe: .appRed
        }
    }
}

private struct FacilityTag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.pretendard(.semiBold, size: 13))
            .kerning(-0.3)
            .foregroundStyle(Color.appBlue)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.appBlue10, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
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
                .frame(width: 14, height: 14)

            Text(text)
                .font(.pretendard(.medium, size: 14))
                .kerning(-0.35)
        }
        .foregroundStyle(Color.appBlue)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.appBlue, lineWidth: 1)
        )
    }
}

#Preview {
    RiskValleyCard(card: DashboardMockData.riskValleys[0])
        .padding()
        .background(Color.appBg)
}
