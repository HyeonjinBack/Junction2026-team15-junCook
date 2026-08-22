//
//  WaterPlayAreaCacheTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 물놀이관리지역 캐시 테스트입니다.
final class WaterPlayAreaCacheTests: XCTestCase {
    private var directoryURL: URL!
    private var cache: WaterPlayAreaCache!

    private let savedAt = Date(timeIntervalSince1970: 1_787_000_000)

    override func setUpWithError() throws {
        try super.setUpWithError()

        directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        cache = WaterPlayAreaCache(
            fileURL: directoryURL.appendingPathComponent("waterplay.json"),
            sidoName: "경상북도"
        )
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directoryURL)
        try super.tearDownWithError()
    }

    func testSavedAreasAreReadBackWithinLifetime() throws {
        cache.save(try sampleAreas(), now: savedAt)

        let loaded = try XCTUnwrap(cache.load(now: savedAt.addingTimeInterval(60 * 60)))

        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0].name, "하옥계곡")
        XCTAssertEqual(loaded[0].averageDepth, 1)
        XCTAssertEqual(loaded[0].maximumDepth, 3)
        XCTAssertTrue(loaded[0].isDangerZone)
        // 좌표는 저장·복원 후에도 그대로 변환되어야 합니다.
        XCTAssertEqual(try XCTUnwrap(loaded[0].coordinate).latitude, 36.2701, accuracy: 0.0005)
    }

    func testExpiredCacheIsIgnored() throws {
        cache.save(try sampleAreas(), now: savedAt)

        let justInside = savedAt.addingTimeInterval(WaterPlayAreaCache.defaultLifetime - 1)
        let justOutside = savedAt.addingTimeInterval(WaterPlayAreaCache.defaultLifetime + 1)

        XCTAssertNotNil(cache.load(now: justInside))
        XCTAssertNil(cache.load(now: justOutside))
    }

    func testCacheFromAnotherRegionIsIgnored() throws {
        cache.save(try sampleAreas(), now: savedAt)

        let otherRegionCache = WaterPlayAreaCache(
            fileURL: directoryURL.appendingPathComponent("waterplay.json"),
            sidoName: "강원특별자치도"
        )

        XCTAssertNil(otherRegionCache.load(now: savedAt))
    }

    func testMissingFileReturnsNil() {
        XCTAssertNil(cache.load(now: savedAt))
    }

    func testCorruptedFileReturnsNilInsteadOfCrashing() throws {
        let fileURL = directoryURL.appendingPathComponent("waterplay.json")
        try Data("깨진 내용".utf8).write(to: fileURL)

        XCTAssertNil(cache.load(now: savedAt))
    }

    func testEmptyAreasAreNotCached() throws {
        // 조회에 실패해 빈 배열이 온 것을 하루치 캐시로 굳히면 안 됩니다.
        cache.save([], now: savedAt)

        XCTAssertNil(cache.load(now: savedAt))
    }

    // MARK: - 헬퍼

    private func sampleAreas() throws -> [WaterPlayAreaDTO] {
        let json = """
        {
          "result" : [ {
            "OBJT_ID" : 1278,
            "PLC_NM" : "하옥계곡",
            "MANAGEMENT" : "위험지역",
            "PLC_TYPE" : "계곡",
            "ADRES" : "경상북도 포항시 죽장면 하옥리 산301",
            "WATER_DEEP" : "3",
            "WATER_AVG" : "1",
            "X" : 14386367.9,
            "Y" : 4337846.857
          } ],
          "totalCount" : 1
        }
        """

        return try JSONDecoder().decode(WaterPlayResponseDTO.self, from: Data(json.utf8)).result
    }
}
