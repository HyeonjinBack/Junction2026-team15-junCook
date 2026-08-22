//
//  RiskSectionHeader.swift
//  ValleyRisk
//

import SwiftUI

/// 위험 계곡 섹션의 타이틀·부제와 갱신 시각/새로고침 버튼입니다.
struct RiskSectionHeader: View {
    let title: String
    let subtitle: String
    let updatedTimeText: String
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                Text(title)
                    .font(.pretendard(.semiBold, size: 20))
                    .kerning(-0.5)
                    .foregroundStyle(.black)

                Spacer()

                HStack(spacing: 4) {
                    Text(updatedTimeText)
                        .font(.pretendard(.medium, size: 16))
                        .kerning(-0.4)

                    Button(action: onRefresh) {
                        Image("refresh-cw")
                            .resizable()
                            .renderingMode(.template)
                            .scaledToFit()
                            .frame(width: 16, height: 16)
                    }
                }
                .foregroundStyle(Color.appGray400)
            }

            Text(subtitle)
                .font(.pretendard(.medium, size: 16))
                .kerning(-0.4)
                .foregroundStyle(Color.appGray400)
        }
    }
}

#Preview {
    RiskSectionHeader(
        title: "잠깐, 여기는 위험해요",
        subtitle: "수위와 기상 정보를 바탕으로 위험도를 측정했어요",
        updatedTimeText: "18:00",
        onRefresh: {}
    )
    .padding()
    .background(Color.appBg)
}
