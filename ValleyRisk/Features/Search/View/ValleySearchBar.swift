//
//  ValleySearchBar.swift
//  ValleyRisk
//

import SwiftUI

/// 계곡명 검색 바입니다.
struct ValleySearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            TextField(
                "",
                text: $text,
                prompt: Text("계곡명을 검색해보세요")
                    .font(.pretendard(.medium, size: 16))
                    .foregroundStyle(Color.appGray400)
            )
            .font(.pretendard(.medium, size: 16))
            .foregroundStyle(.black)

            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.appGray400)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.appBg, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

#Preview {
    @Previewable @State var text = ""
    return ValleySearchBar(text: $text).padding()
}
