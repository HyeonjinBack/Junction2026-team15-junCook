//
//  SearchView.swift
//  ValleyRisk
//

import SwiftUI

/// 검색 탭 화면입니다. (Figma Card list 235:4883)
///
/// 상단 흰 블록(타이틀·서치바·지역 칩)은 고정이고 리스트만 스크롤됩니다.
struct SearchView: View {
    var items: [ValleyListItemDisplay] = SearchMockData.items
    var regions: [String] = SearchMockData.regions
    var detailProvider: (ValleyListItemDisplay) -> ValleyDetailDisplay = { SearchMockData.detail(for: $0) }

    @State private var selectedRegion = SearchListFilter.allRegions
    @State private var sortAscending = false
    @State private var navigationPath: [SearchRoute] = []

    private var filteredItems: [ValleyListItemDisplay] {
        SearchListFilter.apply(
            items,
            query: "",
            region: selectedRegion,
            ascending: sortAscending
        )
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(filteredItems) { item in
                            NavigationLink(value: SearchRoute.detail(item)) {
                                ValleyListRow(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 24)
                    // 커스텀 탭바 높이(약 76pt)에 상단과 같은 간격 24pt를 더해,
                    // 끝까지 내려도 마지막 카드가 탭바에 가리지 않게 합니다.
                    .padding(.bottom, 100)
                }
            }
            .toolbar(.hidden, for: .tabBar)
            .background(
                LinearGradient(colors: [.white, .appBg], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
            .navigationDestination(for: SearchRoute.self) { route in
                switch route {
                case .detail(let item):
                    ValleyDetailView(detail: detailProvider(item))
                case .searchInput:
                    ValleySearchInputView(items: items)
                }
            }
        }
    }

    /// 타이틀·정렬 버튼·서치바·지역 칩이 담긴 상단 흰 블록입니다.
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("계곡 찾기")
                    .font(.pretendard(.semiBold, size: 28))
                    .kerning(-0.7)
                    .foregroundStyle(.black)

                Spacer()

                Button {
                    sortAscending.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Text("위험도순")
                            .font(.pretendard(.medium, size: 16))
                            .kerning(-0.4)

                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(Color.appGray400)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)

            ValleySearchBarButton {
                navigationPath.append(.searchInput)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            RegionFilterChips(regions: regions, selectedRegion: $selectedRegion)
                .padding(.top, 16)
                .padding(.bottom, 16)
        }
        .background(
            Color.white
                .ignoresSafeArea(edges: .top)
                .shadow(color: .black.opacity(0.04), radius: 12, y: 4)
        )
    }
}

#Preview {
    SearchView()
}
