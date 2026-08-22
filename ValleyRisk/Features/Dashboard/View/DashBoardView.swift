//
//  DashBoardView.swift
//  ValleyRisk
//

import SwiftUI

/// 홈 탭 대시보드 화면입니다. (Figma node 174:991)
///
/// 세로 스크롤 없는 고정 레이아웃이고, 계곡 카드 캐러셀만 가로로 스크롤됩니다.
struct DashBoardView: View {
    let summary: DashboardSummaryDisplay
    let riskValleys: [RiskValleyCardDisplay]
    var onRefresh: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DashboardTopBar(onSettingsTap: {})
                .padding(.horizontal, 24)
                .padding(.top, 16)

            DashboardHeaderView(summary: summary)
                .padding(.horizontal, 24)
                .padding(.top, 24)

            RiskSectionHeader(
                title: "잠깐, 여기는 위험해요",
                subtitle: "수위와 기상 정보를 바탕으로 위험도를 측정했어요",
                updatedTimeText: summary.updatedTimeText,
                onRefresh: onRefresh
            )
            .padding(.horizontal, 24)
            .padding(.top, 46)

            RiskValleyCarousel(cards: riskValleys)
                .padding(.top, 12)

            Spacer(minLength: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appBg.ignoresSafeArea())
    }
}

#Preview {
    DashBoardView(
        summary: DashboardMockData.summary,
        riskValleys: DashboardMockData.riskValleys
    )
}
