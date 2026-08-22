//
//  ValleySearchBar.swift
//  ValleyRisk
//

import SwiftUI

/// 검색 입력 화면으로 이동하는 서치바 모양 버튼입니다. (Figma 235:5084)
struct ValleySearchBarButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Text("계곡명으로 검색해보세요")
                    .font(.pretendard(.medium, size: 16))
                    .kerning(-0.4)
                    .foregroundStyle(Color.appGray400)

                Spacer(minLength: 0)

                SearchIcon()
            }
            .padding(16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.appGray300, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// 검정 돋보기 아이콘입니다. (search 에셋)
struct SearchIcon: View {
    var body: some View {
        Image("search")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .frame(width: 20, height: 20)
            .foregroundStyle(.black)
    }
}

#Preview {
    ValleySearchBarButton(action: {})
        .padding()
        .background(Color.appBg)
}
