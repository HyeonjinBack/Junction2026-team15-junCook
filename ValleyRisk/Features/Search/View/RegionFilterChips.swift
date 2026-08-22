//
//  RegionFilterChips.swift
//  ValleyRisk
//

import SwiftUI

/// 지역(시군) 필터 칩 가로 스크롤 줄입니다.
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
                .font(.pretendard(.medium, size: 16))
                .kerning(-0.4)
                .foregroundStyle(isSelected ? Color.appBlue : Color.appGray400)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background {
                    if isSelected {
                        Capsule().fill(Color(hex: 0x0088FF, opacity: 0.2))
                    } else {
                        Capsule().stroke(Color.appGray300, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var selected = "포항"
    return RegionFilterChips(regions: SearchMockData.regions, selectedRegion: $selected)
}
