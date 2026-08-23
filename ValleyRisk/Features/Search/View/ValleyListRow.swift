//
//  ValleyListRow.swift
//  ValleyRisk
//

import SwiftUI

/// 검색 리스트 한 행입니다. (Figma 235:5090 카드)
struct ValleyListRow: View {
    let item: ValleyListItemDisplay

    var body: some View {
        HStack(spacing: 16) {
            thumbnail

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 16) {
                    Text(item.name)
                        .font(.pretendard(.semiBold, size: 16))
                        .kerning(-0.4)
                        .foregroundStyle(.black)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    SafetyBadge(grade: item.riskGrade)
                }

                Text(item.address)
                    .font(.pretendard(.medium, size: 14))
                    .kerning(-0.35)
                    .foregroundStyle(Color.appGray500)
                    .lineLimit(1)
                    .padding(.top, 4)

                // 태그가 없어도 한 줄 높이를 유지해 이름·주소 위치를 고정합니다.
                HStack(spacing: 8) {
                    if item.facilityTags.isEmpty {
                        EmptyFacilityTag()
                    } else {
                        ForEach(item.facilityTags, id: \.self) { tag in
                            FacilityTag(text: tag)
                        }
                    }
                }
                .frame(height: 21, alignment: .leading)
                .padding(.top, 12)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12)
    }

    private var thumbnail: some View {
        Group {
            if let imageURL = item.imageURL {
                CachedAsyncImage(url: imageURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    thumbnailPlaceholder
                }
            } else if let imageName = item.imageName {
                Image(imageName).resizable().scaledToFill()
            } else {
                thumbnailPlaceholder
            }
        }
        .frame(width: 81, height: 81)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var thumbnailPlaceholder: some View {
        ZStack {
            Color.appBg
            Image(systemName: "photo")
                .font(.system(size: 22))
                .foregroundStyle(Color.appGray400)
        }
    }
}

/// 양호/보통/위험 상태 배지입니다.
struct SafetyBadge: View {
    let grade: RiskGrade

    var body: some View {
        Text(grade.safetyLabel)
            .font(.pretendard(.semiBold, size: 14))
            .kerning(-0.35)
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(grade.badgeColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

#Preview {
    VStack(spacing: 12) {
        ForEach(SearchMockData.items.prefix(3)) { item in
            ValleyListRow(item: item)
        }
    }
    .padding()
    .background(Color.appBg)
}
