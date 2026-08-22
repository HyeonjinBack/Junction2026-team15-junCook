//
//  FloodForecastTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 홍수예보 발령 판정 테스트입니다.
///
/// 픽스처는 2026-07-19 경상북도 실제 발령 응답에서 그대로 가져왔습니다.
/// 발령이 없는 동안에는 API가 `990`만 돌려주어 이 자료로만 확인할 수 있습니다.
final class FloodForecastTests: XCTestCase {

    // MARK: - 필드 읽기

    func testForecastReadsStationAndKind() throws {
        let forecast = try decode(
            """
            {
              "ancdt" : "202607190340", "ancnm" : "낙동강홍수통제소장",
              "fctdt" : "202607190430", "fcthgt" : "",
              "kind" : "홍수주의보 발령", "no" : "홍수예보 제 2026-5 호",
              "obsnm" : "예천군(신예천교)", "rvrnm" : "한천",
              "sttcurdt" : "202607190330", "sttcurhgt" : "2.72",
              "sttnm" : "2004668", "wrnaranm" : "예천군"
            }
            """
        )

        XCTAssertEqual(forecast.stationCode, "2004668")
        XCTAssertEqual(forecast.stationName, "예천군(신예천교)")
        XCTAssertEqual(forecast.riverName, "한천")
        XCTAssertEqual(forecast.kind, "홍수주의보 발령")
        XCTAssertEqual(forecast.announcedAt, "202607190340")
        XCTAssertEqual(forecast.forecastAt, "202607190430")
        // 빈 문자열은 값 없음입니다.
        XCTAssertNil(forecast.fields["fcthgt"].flatMap { $0.isEmpty ? nil : $0 })
    }

    // MARK: - 발령 상태 판정

    func testLatestAnnouncementWinsPerStation() throws {
        // 최근 24시간치가 내려와 발령과 해제가 한 목록에 섞입니다.
        let forecasts = [
            try decode(#"{ "ancdt" : "202607190340", "kind" : "홍수주의보 발령", "sttnm" : "2004668", "obsnm" : "예천군(신예천교)", "rvrnm" : "한천" }"#),
            try decode(#"{ "ancdt" : "202607190700", "kind" : "홍수주의보 해제", "sttnm" : "2004668", "obsnm" : "예천군(신예천교)", "rvrnm" : "한천" }"#)
        ]

        let statuses = RegionSummaryBuilder.floodForecastStatuses(forecasts)
        let status = try XCTUnwrap(statuses["2004668"])

        XCTAssertEqual(status.kind, "홍수주의보 해제")
        XCTAssertEqual(status.announcedAt, "202607190700")
        XCTAssertFalse(status.isActive)
    }

    func testActiveAnnouncementIsKept() throws {
        let forecasts = [
            try decode(#"{ "ancdt" : "202607190700", "kind" : "홍수경보 해제", "sttnm" : "2003640" }"#),
            try decode(#"{ "ancdt" : "202607190340", "kind" : "홍수주의보 발령", "sttnm" : "2004668" }"#)
        ]

        let statuses = RegionSummaryBuilder.floodForecastStatuses(forecasts)

        XCTAssertEqual(statuses.count, 2)
        XCTAssertTrue(try XCTUnwrap(statuses["2004668"]).isActive)
        XCTAssertFalse(try XCTUnwrap(statuses["2003640"]).isActive)
    }

    func testForecastWithoutStationCodeIsSkipped() throws {
        // 관측소 코드가 없으면 계곡에 붙일 방법이 없어 제외합니다.
        let forecasts = [try decode(#"{ "ancdt" : "202607190340", "kind" : "홍수주의보 발령" }"#)]

        XCTAssertTrue(RegionSummaryBuilder.floodForecastStatuses(forecasts).isEmpty)
    }

    func testEmptyForecastListHasNoStatus() {
        XCTAssertTrue(RegionSummaryBuilder.floodForecastStatuses([]).isEmpty)
    }

    // MARK: - 헬퍼

    private func decode(_ json: String) throws -> FloodForecastDTO {
        try JSONDecoder().decode(FloodForecastDTO.self, from: Data(json.utf8))
    }
}
