//
//  DashboardSnapshotStore.swift
//  ValleyRisk
//

import Foundation

/// 마지막으로 성공한 대시보드 표시 데이터입니다. 앱 시작 시 즉시 보여주는 용도입니다.
nonisolated struct DashboardSnapshot: Codable {
    let savedAt: Date
    let summary: DashboardSummaryDisplay
    let riskValleyCards: [RiskValleyCardDisplay]
    let searchItems: [ValleyListItemDisplay]
    let searchRegions: [String]
    let searchDetails: [String: ValleyDetailDisplay]
    /// 계곡 고유 ID를 키로 한 `printValleyDetails` 출력 원문입니다.
    let valleyDetailTexts: [String: String]?

    init(
        savedAt: Date,
        summary: DashboardSummaryDisplay,
        riskValleyCards: [RiskValleyCardDisplay],
        searchItems: [ValleyListItemDisplay],
        searchRegions: [String],
        searchDetails: [String: ValleyDetailDisplay],
        valleyDetailTexts: [String: String]? = nil
    ) {
        self.savedAt = savedAt
        self.summary = summary
        self.riskValleyCards = riskValleyCards
        self.searchItems = searchItems
        self.searchRegions = searchRegions
        self.searchDetails = searchDetails
        self.valleyDetailTexts = valleyDetailTexts
    }
}

/// 대시보드 스냅샷을 caches 디렉터리 JSON으로 저장/로드합니다. (stale-while-revalidate)
nonisolated enum DashboardSnapshotStore {

    static var defaultURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return caches.appendingPathComponent("DashboardSnapshot.json")
    }

    static func load(from url: URL = defaultURL) -> DashboardSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(DashboardSnapshot.self, from: data)
    }

    static func save(_ snapshot: DashboardSnapshot, to url: URL = defaultURL) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
