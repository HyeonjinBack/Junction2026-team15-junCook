//
//  WaterPlayAreaCache.swift
//  ValleyRisk
//

import Foundation

/// 물놀이관리지역 목록을 파일 하나에 담아 두는 캐시입니다.
///
/// 이 자료를 캐싱하는 이유는 두 가지입니다.
///
/// 1. **바뀌지 않는 자료입니다.**
///    수심(`WATER_AVG`, `WATER_DEEP`)과 관리등급은 지자체가 현장을 측량해 등록한 값이라,
///    실시간 관측값과 달리 하루 안에 달라질 일이 없습니다. 앱을 켤 때마다 새로 받을 이유가 없습니다.
///
/// 2. **호출 수가 가장 많은 조회입니다.**
///    이 API는 한 페이지에 10건씩만 내려주고 페이지 크기를 조정할 수 없어서,
///    경상북도 240곳을 받으려면 24번을 불러야 합니다. 앱 실행 1회에 드는 전체 호출(약 43회) 중 절반이 넘습니다.
///    게다가 생활안전지도가 웹 화면용으로 쓰는 비공식 엔드포인트라 허용 호출량이 공개돼 있지 않습니다.
///    막히면 수심 기능이 통째로 죽으므로, 두드리는 횟수를 줄여 두는 편이 안전합니다.
///
/// 캐시가 살아 있으면 호출이 24회에서 0회가 됩니다.
nonisolated struct WaterPlayAreaCache {
    /// 캐시를 믿고 쓸 기간입니다. 정적 자료라 하루면 충분합니다.
    static let defaultLifetime: TimeInterval = 24 * 60 * 60

    /// 기본 저장 위치입니다.
    ///
    /// 캐시 디렉터리는 기기 용량이 부족하면 시스템이 지울 수 있는 곳입니다.
    /// 지워져도 다시 받으면 그만인 자료라 문서 디렉터리 대신 여기에 둡니다.
    static func defaultFileURL(fileManager: FileManager = .default) -> URL {
        let directoryURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory

        return directoryURL.appendingPathComponent("water-play-areas.json")
    }

    let fileURL: URL
    /// 어느 시도를 받아 둔 캐시인지입니다. 대상 지역이 바뀌면 캐시를 버려야 합니다.
    let sidoName: String
    let lifetime: TimeInterval

    init(
        fileURL: URL = WaterPlayAreaCache.defaultFileURL(),
        sidoName: String,
        lifetime: TimeInterval = WaterPlayAreaCache.defaultLifetime
    ) {
        self.fileURL = fileURL
        self.sidoName = sidoName
        self.lifetime = lifetime
    }

    /// 아직 쓸 수 있는 캐시를 읽습니다.
    ///
    /// 파일이 없거나, 기간이 지났거나, 다른 지역 캐시거나, 내용이 깨져 있으면 `nil`입니다.
    /// 캐시를 못 읽는 것은 오류가 아니라 "새로 받아야 한다"는 뜻이라 조용히 넘어갑니다.
    func load(now: Date = Date()) -> [WaterPlayAreaDTO]? {
        guard
            let data = try? Data(contentsOf: fileURL),
            let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data)
        else {
            return nil
        }

        guard snapshot.sidoName == sidoName else { return nil }
        guard now.timeIntervalSince(snapshot.savedAt) <= lifetime else { return nil }
        guard !snapshot.areas.isEmpty else { return nil }

        return snapshot.areas
    }

    /// 받아 온 목록을 저장합니다.
    ///
    /// 빈 배열은 저장하지 않습니다. 조회에 실패해 비어 있는 결과를 하루치 캐시로 굳혀 버리면,
    /// 그 사이에는 다시 받아 볼 기회조차 없어지기 때문입니다.
    func save(_ areas: [WaterPlayAreaDTO], now: Date = Date()) {
        guard !areas.isEmpty else { return }

        let snapshot = Snapshot(savedAt: now, sidoName: sidoName, areas: areas)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }

        try? data.write(to: fileURL, options: .atomic)
    }

    /// 저장 시각과 지역을 목록에 함께 묶어 두는 봉투입니다.
    private struct Snapshot: Codable {
        let savedAt: Date
        let sidoName: String
        let areas: [WaterPlayAreaDTO]
    }
}
