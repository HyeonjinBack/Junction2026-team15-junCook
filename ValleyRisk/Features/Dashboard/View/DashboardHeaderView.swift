//
//  DashboardHeaderView.swift
//  ValleyRisk
//

import SwiftUI

/// 날짜·헤드라인·요약 칩과 수위 게이지를 묶은 대시보드 헤더입니다.
///
/// 왼쪽 열의 요약 칩과 오른쪽 게이지의 변화량 칩이 같은 줄에 오도록 bottom 정렬합니다.
struct DashboardHeaderView: View {
    let summary: DashboardSummaryDisplay

    var body: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Text(summary.dateText)
                    .font(.pretendard(.medium, size: 16))
                    .kerning(-0.4)
                    .foregroundStyle(Color.appGray500)

                headline
                    .padding(.top, 8)

                TrendSummaryChips(chips: summary.trendChips)
                    .padding(.top, 20)
            }

            Spacer(minLength: 8)

            WaterLevelGaugeView(
                fillRatio: summary.gaugeFillRatio,
                deltaText: summary.levelDeltaText
            )
        }
    }

    private var headline: some View {
        (Text(summary.headlinePrefix).foregroundColor(.black)
            + Text(summary.headlineHighlight).foregroundColor(summary.headlineHighlightColor)
            + Text(summary.headlineSuffix).foregroundColor(.black))
            .font(.pretendard(.semiBold, size: 28))
            .kerning(-0.7)
            .lineSpacing(8)
    }
}

#Preview {
    DashboardHeaderView(summary: DashboardMockData.summary)
        .padding()
        .background(Color.appBg)
}
