//
//  DashboardHeaderView.swift
//  ValleyRisk
//

import SwiftUI

/// 날짜·헤드라인과 변화량·상승/하강/유지 칩 줄을 묶은 대시보드 헤더입니다. (Figma 279:6698)
struct DashboardHeaderView: View {
    let summary: DashboardSummaryDisplay

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(summary.dateText)
                .font(.pretendard(.medium, size: 16))
                .kerning(-0.4)
                .foregroundStyle(Color.appGray500)

            headline
                .padding(.top, 8)

            HStack(spacing: 8) {
                Text(summary.levelDeltaText)
                    .font(.pretendard(.semiBold, size: 14))
                    .kerning(-0.35)
                    .foregroundStyle(Color.appBlue)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.appBlue10, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                ForEach(summary.trendChips) { chip in
                    Text(chip.text)
                        .font(.pretendard(.semiBold, size: 14))
                        .kerning(-0.35)
                        .foregroundStyle(Color.appGray400)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.appBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .padding(.top, 16)
        }
    }

    private var headline: some View {
        let prefix = Text(summary.headlinePrefix).foregroundColor(.black)
        let highlight = Text(summary.headlineHighlight).foregroundColor(summary.trend.color)
        let suffix = Text(summary.headlineSuffix).foregroundColor(.black)

        return Text("\(prefix)\(highlight)\(suffix)")
            .font(.pretendard(.semiBold, size: 28))
            .kerning(-0.7)
            .lineSpacing(8)
    }
}

#Preview {
    DashboardHeaderView(summary: DashboardMockData.summary)
        .padding()
        .background(Color.white)
}
