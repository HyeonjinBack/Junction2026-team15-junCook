//
//  SearchListFilter.swift
//  ValleyRisk
//

import Foundation

/// 검색 리스트의 검색어·지역 필터와 위험도 정렬입니다. 순수 함수라 뷰 없이 테스트합니다.
nonisolated enum SearchListFilter {

    /// 지역 필터에서 전체를 뜻하는 값입니다.
    static let allRegions = "전체"

    /// - Parameters:
    ///   - query: 계곡명 부분 일치 검색어. 앞뒤 공백은 무시합니다.
    ///   - region: 시군 이름. nil 또는 "전체"면 필터하지 않습니다.
    ///   - ascending: false면 위험도 높은 순(기본), true면 낮은 순입니다.
    static func apply(
        _ items: [ValleyListItemDisplay],
        query: String,
        region: String?,
        ascending: Bool
    ) -> [ValleyListItemDisplay] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)

        return items
            .filter { item in
                trimmedQuery.isEmpty || item.name.localizedStandardContains(trimmedQuery)
            }
            .filter { item in
                guard let region, region != allRegions else { return true }
                return item.region == region
            }
            .sorted { first, second in
                if first.dhri != second.dhri {
                    return ascending ? first.dhri < second.dhri : first.dhri > second.dhri
                }
                return first.name < second.name
            }
    }
}
