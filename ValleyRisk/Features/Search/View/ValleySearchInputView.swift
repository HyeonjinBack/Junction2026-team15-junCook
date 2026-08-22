//
//  ValleySearchInputView.swift
//  ValleyRisk
//

import SwiftUI

/// 서치바를 눌렀을 때 나오는 검색 입력 화면입니다. (Figma Card list 235:5440)
struct ValleySearchInputView: View {
    let items: [ValleyListItemDisplay]

    @State private var query = ""
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    private var results: [ValleyListItemDisplay] {
        SearchListFilter.apply(items, query: query, region: nil, ascending: false)
    }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 16)
                .background(
                    Color.white
                        .ignoresSafeArea(edges: .top)
                        .shadow(color: .black.opacity(0.04), radius: 12, y: 4)
                )

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(results) { item in
                        NavigationLink(value: SearchRoute.detail(item)) {
                            resultRow(item)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .background(
            LinearGradient(colors: [.white, .appBg], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { isFocused = true }
    }

    private var searchBar: some View {
        HStack(spacing: 16) {
            HStack(spacing: 4) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.black)
                }
                .buttonStyle(.plain)

                TextField(
                    "",
                    text: $query,
                    prompt: Text("계곡명으로 검색해보세요")
                        .font(.pretendard(.medium, size: 16))
                        .foregroundStyle(Color.appGray400)
                )
                .font(.pretendard(.semiBold, size: 16))
                .foregroundStyle(.black)
                .focused($isFocused)
                .submitLabel(.search)
            }

            SearchIcon()
        }
        .padding(16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.appGray300, lineWidth: 1)
        )
    }

    private func resultRow(_ item: ValleyListItemDisplay) -> some View {
        VStack(alignment: .leading, spacing: 4) {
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
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.appGray200)
                .frame(height: 1)
        }
    }
}

#Preview {
    NavigationStack {
        ValleySearchInputView(items: SearchMockData.items)
    }
}
