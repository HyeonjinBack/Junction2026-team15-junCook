//
//  RiskValleyCarousel.swift
//  ValleyRisk
//

import SwiftUI

/// 위험 계곡 카드를 가로로 넘겨 보는 캐러셀입니다.
struct RiskValleyCarousel: View {
    let cards: [RiskValleyCardDisplay]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(cards) { card in
                    RiskValleyCard(card: card)
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, 12)
        }
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.horizontal, 24, for: .scrollContent)
    }
}

#Preview {
    RiskValleyCarousel(cards: DashboardMockData.riskValleys)
        .background(Color.appBg)
}
