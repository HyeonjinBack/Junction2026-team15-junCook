//
//  SearchView.swift
//  ValleyRisk
//

import SwiftUI

/// 검색 탭 화면입니다. (Figma Card list 185:954)
struct SearchView: View {
    var items: [ValleyListItemDisplay] = SearchMockData.items
    var regions: [String] = SearchMockData.regions
    var detailProvider: (ValleyListItemDisplay) -> ValleyDetailDisplay = { SearchMockData.detail(for: $0) }

    @State private var query = ""
    @State private var selectedRegion = SearchListFilter.allRegions
    @State private var sortAscending = false
    @State private var navigationPath: [ValleyListItemDisplay] = []

    private var filteredItems: [ValleyListItemDisplay] {
        SearchListFilter.apply(
            items,
            query: query,
            region: selectedRegion,
            ascending: sortAscending
        )
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    DashboardTopBar(onSettingsTap: {})
                        .padding(.horizontal, 24)
                        .padding(.top, 16)

                    ValleySearchBar(text: $query)
                        .padding(.horizontal, 16)
                        .padding(.top, 24)

                    RegionFilterChips(regions: regions, selectedRegion: $selectedRegion)
                        .padding(.top, 14)

                    listHeader
                        .padding(.horizontal, 24)
                        .padding(.top, 32)

                    LazyVStack(spacing: 8) {
                        ForEach(filteredItems) { item in
                            NavigationLink(value: item) {
                                ValleyListRow(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 23)
                    .padding(.top, 16)
                }
                .padding(.bottom, 24)
            }
            .background(
                LinearGradient(
                    colors: [.white, .appBg],
                    startPoint: .top,
                    endPoint: UnitPoint(x: 0.5, y: 0.64)
                )
                .ignoresSafeArea()
            )
            .navigationDestination(for: ValleyListItemDisplay.self) { item in
                ValleyDetailView(detail: detailProvider(item))
            }
        }
    }

    private var listHeader: some View {
        HStack {
            Text("계곡 목록")
                .font(.pretendard(.semiBold, size: 20))
                .kerning(-0.5)
                .foregroundStyle(.black)

            Spacer()

            Button {
                sortAscending.toggle()
            } label: {
                HStack(spacing: 0) {
                    Text("위험도순")
                        .font(.pretendard(.medium, size: 16))
                        .kerning(-0.4)

                    Image(systemName: sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.leading, 4)
                }
                .foregroundStyle(Color.appGray400)
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    SearchView()
}
