//
//  ValleyListRow.swift
//  ValleyRisk
//

import SwiftUI

/// 검색 리스트 한 행입니다. (Figma 111pt 흰 카드)
struct ValleyListRow: View {
    let item: ValleyListItemDisplay

    var body: some View {
        HStack(spacing: 13) {
            thumbnail

            VStack(alignment: .leading, spacing: 0) {
                Text(item.name)
                    .font(.pretendard(.semiBold, size: 18))
                    .kerning(-0.45)
                    .foregroundStyle(.black)
                    .lineLimit(1)

                Text(item.address)
                    .font(.pretendard(.medium, size: 14))
                    .kerning(-0.35)
                    .foregroundStyle(Color.appGray500)
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    ForEach(item.facilityTags, id: \.self) { tag in
                        Text(tag)
                            .font(.pretendard(.semiBold, size: 12))
                            .kerning(-0.3)
                            .foregroundStyle(Color.appBlue)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Color.appBlue10, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                }
            }

            Spacer(minLength: 8)

            SafetyBadge(grade: item.riskGrade)
        }
        .padding(.vertical, 15)
        .padding(.leading, 13)
        .padding(.trailing, 16)
        .frame(height: 111)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var thumbnail: some View {
        Group {
            if let imageURL = item.imageURL {
                AsyncImage(url: imageURL) { image in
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
        .frame(width: 83, height: 82)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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

/// 양호/보통/위험 상태 캡슐 배지입니다.
struct SafetyBadge: View {
    let grade: RiskGrade

    var body: some View {
        Text(grade.safetyLabel)
            .font(.pretendard(.semiBold, size: 14))
            .kerning(-0.35)
            .foregroundStyle(.white)
            .padding(.vertical, 2)
            .frame(width: 45)
            .background(grade.badgeColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

#Preview {
    VStack(spacing: 8) {
        ForEach(SearchMockData.items.prefix(3)) { item in
            ValleyListRow(item: item)
        }
    }
    .padding()
    .background(Color.appBg)
}
