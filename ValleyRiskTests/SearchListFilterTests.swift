//
//  SearchListFilterTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 검색 화면의 검색어·지역 필터와 위험도 정렬 테스트입니다.
final class SearchListFilterTests: XCTestCase {

    private func makeItem(
        name: String,
        region: String,
        dhri: Double,
        grade: RiskGrade = .caution
    ) -> ValleyListItemDisplay {
        ValleyListItemDisplay(
            id: name,
            name: name,
            address: "경상북도 \(region)",
            region: region,
            facilityTags: [],
            riskGrade: grade,
            dhri: dhri,
            imageURL: nil,
            imageName: nil
        )
    }

    private var items: [ValleyListItemDisplay] {
        [
            makeItem(name: "고선계곡(구마계곡)", region: "봉화", dhri: 0.62, grade: .danger),
            makeItem(name: "대가천계곡", region: "성주", dhri: 0.31),
            makeItem(name: "불영계곡", region: "울진", dhri: 0.48),
            makeItem(name: "죽계구곡", region: "영주", dhri: 0.12, grade: .safe)
        ]
    }

    func testDefaultSortIsRiskDescending() {
        let result = SearchListFilter.apply(items, query: "", region: nil, ascending: false)
        XCTAssertEqual(result.map(\.name), ["고선계곡(구마계곡)", "불영계곡", "대가천계곡", "죽계구곡"])
    }

    func testAscendingSortPutsSafestFirst() {
        let result = SearchListFilter.apply(items, query: "", region: nil, ascending: true)
        XCTAssertEqual(result.map(\.name), ["죽계구곡", "대가천계곡", "불영계곡", "고선계곡(구마계곡)"])
    }

    func testQueryFiltersByNameSubstring() {
        let result = SearchListFilter.apply(items, query: "계곡", region: nil, ascending: false)
        XCTAssertEqual(result.count, 3)
        XCTAssertFalse(result.contains { $0.name == "죽계구곡" })
    }

    func testQueryIsWhitespaceTrimmed() {
        let result = SearchListFilter.apply(items, query: "  불영  ", region: nil, ascending: false)
        XCTAssertEqual(result.map(\.name), ["불영계곡"])
    }

    func testRegionFilters() {
        let result = SearchListFilter.apply(items, query: "", region: "봉화", ascending: false)
        XCTAssertEqual(result.map(\.name), ["고선계곡(구마계곡)"])
    }

    func testRegionAllPassesEverything() {
        let result = SearchListFilter.apply(items, query: "", region: "전체", ascending: false)
        XCTAssertEqual(result.count, 4)
    }

    func testQueryAndRegionCombine() {
        let result = SearchListFilter.apply(items, query: "계곡", region: "성주", ascending: false)
        XCTAssertEqual(result.map(\.name), ["대가천계곡"])
    }

    func testTieBreaksByNameAscending() {
        let tied = [
            makeItem(name: "나계곡", region: "봉화", dhri: 0.5),
            makeItem(name: "가계곡", region: "봉화", dhri: 0.5)
        ]
        let result = SearchListFilter.apply(tied, query: "", region: nil, ascending: false)
        XCTAssertEqual(result.map(\.name), ["가계곡", "나계곡"])
    }
}
