//
//  RegionFilterChips.swift
//  ValleyRisk
//

import SwiftUI

/// 지역(시군) 필터 칩 가로 스크롤 줄입니다. (선택=파랑 채움, 비선택=연회색 채움)
struct RegionFilterChips: View {
    let regions: [String]
    @Binding var selectedRegion: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(regions, id: \.self) { region in
                    chip(for: region)
                }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
    }

    private func chip(for region: String) -> some View {
        let isSelected = region == selectedRegion

        return Button {
            selectedRegion = region
        } label: {
            Text(region)
                .font(.pretendard(.semiBold, size: 16))
                .kerning(-0.4)
                .foregroundStyle(isSelected ? .white : Color.appGray400)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(isSelected ? Color.appBlue : Color.appBg))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var selected = "포항"
    return RegionFilterChips(regions: SearchMockData.regions, selectedRegion: $selected)
        .padding(.vertical)
        .background(Color.white)
}
