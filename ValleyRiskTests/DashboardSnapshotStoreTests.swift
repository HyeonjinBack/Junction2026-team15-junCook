//
//  DashboardSnapshotStoreTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 대시보드 스냅샷 디스크 캐시 테스트입니다.
final class DashboardSnapshotStoreTests: XCTestCase {

    private var temporaryURL: URL!

    override func setUp() {
        super.setUp()
        temporaryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("snapshot-test-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: temporaryURL)
        super.tearDown()
    }

    private func makeSnapshot() -> DashboardSnapshot {
        DashboardSnapshot(
            savedAt: Date(timeIntervalSince1970: 1_787_000_000),
            summary: DashboardSummaryDisplay(
                dateText: "8월 22일 토요일",
                headlinePrefix: "지금 경상북도\n계곡의 평균 수위는\n",
                headlineHighlight: "낮아지고",
                trend: .falling,
                headlineSuffix: " 있어요",
                gaugeFillRatio: 24 / 117,
                levelDeltaText: "-0.01m",
                trendChips: [TrendChipDisplay(label: "상승", count: 0)],
                updatedTimeText: "18:00"
            ),
            riskValleyCards: [
                RiskValleyCardDisplay(
                    id: "고선계곡", name: "고선계곡", riskGrade: .danger, riskLabel: "위험",
                    address: "경상북도 봉화군", facilityTags: ["인명 구조함"],
                    metrics: [MetricDisplay(label: "수위", value: "2.10m", detail: "(-0.01m/60분)")],
                    predictionText: "예측 문구",
                    imageURL: URL(string: "https://example.com/a.jpg"), imageName: nil
                )
            ],
            searchItems: [
                ValleyListItemDisplay(
                    id: "고선계곡", name: "고선계곡", address: "경상북도 봉화군", region: "봉화",
                    facilityTags: [], riskGrade: .caution, dhri: 0.4,
                    imageURL: nil, imageName: nil
                )
            ],
            searchRegions: ["전체", "봉화"],
            searchDetails: [
                "고선계곡": ValleyDetailDisplay(
                    name: "고선계곡", address: "경상북도 봉화군", riskGrade: .caution,
                    heroImageURL: nil, heroImageName: nil,
                    facilityTags: ["인명 구조함"],
                    metrics: [MetricDisplay(label: "수심", value: "1.0m~2.0m")],
                    noticeText: "오늘 해당 지역은 맑을 예정이에요. 수위 변화는 비교적 적은 편이에요.",
                    rescueBoxCoordinates: [GeoCoordinate(latitude: 36.98, longitude: 128.96)],
                    rescuerCoordinates: []
                )
            ]
        )
    }

    func testSaveThenLoadRoundTrip() {
        let snapshot = makeSnapshot()
        DashboardSnapshotStore.save(snapshot, to: temporaryURL)

        let loaded = DashboardSnapshotStore.load(from: temporaryURL)
        XCTAssertEqual(loaded?.summary, snapshot.summary)
        XCTAssertEqual(loaded?.riskValleyCards, snapshot.riskValleyCards)
        XCTAssertEqual(loaded?.searchItems, snapshot.searchItems)
        XCTAssertEqual(loaded?.searchRegions, snapshot.searchRegions)
        XCTAssertEqual(loaded?.searchDetails, snapshot.searchDetails)
        XCTAssertEqual(loaded?.savedAt, snapshot.savedAt)
    }

    func testLoadWithoutFileReturnsNil() {
        XCTAssertNil(DashboardSnapshotStore.load(from: temporaryURL))
    }

    func testCorruptedFileReturnsNil() throws {
        try Data("깨진 데이터".utf8).write(to: temporaryURL)
        XCTAssertNil(DashboardSnapshotStore.load(from: temporaryURL))
    }
}
