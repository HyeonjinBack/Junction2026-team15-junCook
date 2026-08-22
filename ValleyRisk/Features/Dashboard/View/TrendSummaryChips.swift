//
//  TrendSummaryChips.swift
//  ValleyRisk
//

import SwiftUI

/// 상승/하강/유지 카운트를 나열하는 요약 칩 줄입니다.
struct TrendSummaryChips: View {
    let chips: [TrendChipDisplay]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(chips) { chip in
                Text(chip.text)
                    .font(.pretendard(.semiBold, size: 14))
                    .kerning(-0.35)
                    .foregroundStyle(Color.appGray500)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Color.appGray200, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
}

#Preview {
    TrendSummaryChips(chips: DashboardMockData.summary.trendChips)
        .padding()
        .background(Color.appBg)
}
