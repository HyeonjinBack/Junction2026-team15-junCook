//
//  RiskSectionHeader.swift
//  ValleyRisk
//

import SwiftUI

/// 계곡 카드 섹션의 타이틀·부제입니다.
struct RiskSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.pretendard(.semiBold, size: 20))
                .kerning(-0.5)
                .foregroundStyle(.black)

            Text(subtitle)
                .font(.pretendard(.medium, size: 16))
                .kerning(-0.4)
                .foregroundStyle(Color.appGray400)
        }
    }
}

#Preview {
    RiskSectionHeader(
        title: "내 근처 계곡 상황",
        subtitle: "나와 가까운 계곡의 안전 정보를 확인하세요"
    )
    .padding()
    .background(Color.appBg)
}
