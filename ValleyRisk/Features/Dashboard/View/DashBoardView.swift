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
            DashboardTopBar()
                .padding(.horizontal, 24)
                .padding(.top, 16)

            DashboardHeaderView(summary: summary)
                .padding(.horizontal, 24)
                .padding(.top, 24)

            RiskSectionHeader(
                title: "내 근처 계곡 상황",
                subtitle: "나와 가까운 계곡의 안전 정보를 확인하세요"
            )
            .padding(.horizontal, 24)
            .padding(.top, 46)

            RiskValleyCarousel(cards: riskValleys)
                .padding(.top, 12)

            Spacer(minLength: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [.white, .appBg], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }
}

#Preview {
    DashBoardView(
        summary: DashboardMockData.summary,
        riskValleys: DashboardMockData.riskValleys
    )
}
