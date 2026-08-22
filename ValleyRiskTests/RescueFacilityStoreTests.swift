//
//  RescueFacilityStoreTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 인명구조함·위험표지판 표준데이터 로드와 반경 매칭 테스트입니다.
///
/// 픽스처는 전국인명구조함및위험표지판표준데이터(공공데이터포털, 2026-06 기준)의
/// 실제 레코드 형식을 그대로 따릅니다.
final class RescueFacilityStoreTests: XCTestCase {

    private let fixture = """
    {"fields":[{"id":"관리번호"},{"id":"구분명"},{"id":"시도명"},{"id":"위도"},{"id":"경도"}],
     "records":[
      {"관리번호":"75","구분명":"인명구조함","시도명":"경상북도","시군구명":"영천시",
       "소재지지번주소":"경상북도 영천시 금호읍 신대리 376-1","위도":"35.92550988","경도":"128.862753"},
      {"관리번호":"76","구분명":"위험표지판","시도명":"경상북도","시군구명":"영천시",
       "소재지지번주소":"경상북도 영천시","위도":"35.93000000","경도":"128.870000"},
      {"관리번호":"위천-3","구분명":"인명구조함","시도명":"경상남도","시군구명":"거창군",
       "소재지지번주소":"경상남도 거창군","위도":"35.70288948","경도":"127.8638906"},
      {"관리번호":"99","구분명":"인명구조함","시도명":"경상북도","시군구명":"포항시",
       "소재지지번주소":"경상북도 포항시","위도":"","경도":""}
     ]}
    """

    private func makeStore() throws -> RescueFacilityStore {
        try RescueFacilityStore(data: Data(fixture.utf8))
    }

    func testLoadsRecordsWithValidCoordinatesRegardlessOfProvince() throws {
        let store = try makeStore()
        // 시도 필터 없이 반경 매칭만 쓰므로 경남 1건 포함, 좌표 없는 1건만 제외 → 3건
        XCTAssertEqual(store.facilityCount, 3)
    }

    func testTagsWithinRadius() throws {
        let store = try makeStore()
        // 영천 신대리 근처 좌표 (구조함·표지판 모두 5km 안)
        let tags = store.facilityTags(
            near: GeoCoordinate(latitude: 35.926, longitude: 128.863)
        )
        XCTAssertEqual(tags, ["인명 구조함", "위험 표지판"])
    }

    func testNoTagsOutsideRadius() throws {
        let store = try makeStore()
        // 봉화군 (영천에서 100km 이상)
        let tags = store.facilityTags(
            near: GeoCoordinate(latitude: 36.98, longitude: 128.96)
        )
        XCTAssertTrue(tags.isEmpty)
    }

    func testCoordinatesReturnsOnlyRescueBoxesWithinRadius() throws {
        let store = try makeStore()
        // 영천 근처: 구조함 1건만 (위험표지판은 category가 달라 제외)
        let coordinates = store.coordinates(
            near: GeoCoordinate(latitude: 35.926, longitude: 128.863)
        )
        XCTAssertEqual(coordinates.count, 1)
        XCTAssertEqual(coordinates.first?.latitude ?? 0, 35.92550988, accuracy: 0.0001)
    }

    func testCoordinatesWithNilCategoryReturnsAllWithinRadius() throws {
        let fireFixture = """
        {"fields":[],"records":[
          {"구분명":"소방서","시도명":"경상북도","위도":"35.99581","경도":"128.388162"},
          {"구분명":"119안전센터","시도명":"경상북도","위도":"35.99700","경도":"128.39000"}
        ]}
        """
        let store = try RescueFacilityStore(data: Data(fireFixture.utf8))
        let all = store.coordinates(
            near: GeoCoordinate(latitude: 35.996, longitude: 128.388),
            category: nil,
            radiusKilometers: 10
        )
        XCTAssertEqual(all.count, 2)
    }

    func testBundledFireStationsLoad() throws {
        let store = RescueFacilityStore.loadFromBundle(resource: "FireStations")
        XCTAssertNotNil(store)
        // 전국 소방서 215 + 119안전센터 1,001 = 1,216건
        XCTAssertEqual(store!.facilityCount, 1216)
    }

    func testBundledDataLoads() throws {
        let store = RescueFacilityStore.loadFromBundle()
        XCTAssertNotNil(store)
        // 시도 필터 제거로 전국 유효 레코드(약 930건)가 로드됩니다.
        XCTAssertGreaterThan(store!.facilityCount, 800)
    }
}
