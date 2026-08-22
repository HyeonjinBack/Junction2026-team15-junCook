//
//  WaterLevelTrendTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 수위 변화량 계산 테스트입니다.
///
/// 픽스처는 2026-08-22 봉화군(삼계1교) 실제 응답에서 그대로 가져왔습니다.
final class WaterLevelTrendTests: XCTestCase {

    func testTrendReadsLatestValueAndChange() throws {
        // 기간 조회 응답은 최신순으로 내려옵니다.
        let trend = WaterLevelTrend(
            stationCode: "2004604",
            observations: try observations([
                ("202608221740", "2.02"),
                ("202608221730", "2.02"),
                ("202608221720", "2.02"),
                ("202608221710", "2.03"),
                ("202608221700", "2.03"),
                ("202608221650", "2.03"),
                ("202608221640", "2.03")
            ])
        )

        XCTAssertEqual(trend.latestLevel, 2.02)
        XCTAssertEqual(trend.observedAt, "202608221740")
        XCTAssertEqual(try XCTUnwrap(trend.change), -0.01, accuracy: 0.0001)
        XCTAssertEqual(trend.sampleCount, 7)
    }

    func testTrendSortsByObservationTime() throws {
        // 순서를 보장받을 수 없으므로 관측시각으로 다시 세웁니다.
        let trend = WaterLevelTrend(
            stationCode: "2004604",
            observations: try observations([
                ("202608221700", "1.50"),
                ("202608221740", "1.80"),
                ("202608221720", "1.60")
            ])
        )

        XCTAssertEqual(trend.latestLevel, 1.80)
        XCTAssertEqual(trend.observedAt, "202608221740")
        XCTAssertEqual(try XCTUnwrap(trend.change), 0.30, accuracy: 0.0001)
    }

    func testTrendWithSingleObservationHasNoChange() throws {
        let trend = WaterLevelTrend(
            stationCode: "2004604",
            observations: try observations([("202608221740", "2.02")])
        )

        XCTAssertEqual(trend.latestLevel, 2.02)
        XCTAssertNil(trend.change)
        XCTAssertEqual(trend.sampleCount, 1)
    }

    func testTrendSkipsBlankMeasurements() throws {
        let trend = WaterLevelTrend(
            stationCode: "2004604",
            observations: try observations([
                ("202608221740", " "),
                ("202608221730", "2.05"),
                ("202608221640", "2.00")
            ])
        )

        // 값이 없는 관측은 최신값에서도 변화량에서도 빠집니다.
        XCTAssertEqual(trend.latestLevel, 2.05)
        XCTAssertEqual(trend.observedAt, "202608221730")
        XCTAssertEqual(try XCTUnwrap(trend.change), 0.05, accuracy: 0.0001)
        XCTAssertEqual(trend.sampleCount, 2)
    }

    func testEmptyTrendHasNoValues() {
        let trend = WaterLevelTrend(stationCode: "2004604", observations: [])

        XCTAssertNil(trend.latestLevel)
        XCTAssertNil(trend.observedAt)
        XCTAssertNil(trend.change)
        XCTAssertEqual(trend.sampleCount, 0)
    }

    func testTrendReadsLatestFlowRate() throws {
        let trend = WaterLevelTrend(
            stationCode: "2004604",
            observations: try observations([
                ("202608221740", "2.02", "1.25"),
                ("202608221730", "2.02", "1.20")
            ])
        )

        XCTAssertEqual(trend.latestFlowRate, 1.25)
    }

    func testMissingFlowRateIsNil() throws {
        // 유량을 재지 않는 관측소가 많아 수위만 있고 유량은 비어 있는 경우가 흔합니다.
        let trend = WaterLevelTrend(
            stationCode: "2004604",
            observations: try observations([("202608221740", "2.02", " ")])
        )

        XCTAssertEqual(trend.latestLevel, 2.02)
        XCTAssertNil(trend.latestFlowRate)
    }

    // MARK: - 지역 요약 반영

    func testRegionSummaryCountsRisingAndFallingValleys() throws {
        let stations = try decodeWaterLevelStations(
            """
            [
              { "wlobscd" : "1", "obsnm" : "오름관측소", "addr" : "경상북도",
                "lon" : "128-00-00", "lat" : "36-00-00 ", "attwl" : "4.00" },
              { "wlobscd" : "2", "obsnm" : "내림관측소", "addr" : "경상북도",
                "lon" : "129-00-00", "lat" : "36-00-00 ", "attwl" : "4.00" }
            ]
            """
        )
        let trends = [
            "1": WaterLevelTrend(stationCode: "1", observations: try observations([
                ("202608221740", "2.10"), ("202608221640", "2.00")
            ])),
            "2": WaterLevelTrend(stationCode: "2", observations: try observations([
                ("202608221740", "1.90"), ("202608221640", "2.00")
            ]))
        ]

        let summary = RegionSummaryBuilder.waterLevel(
            valleys: [
                ValleyPoint(name: "오름계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0)),
                ValleyPoint(name: "내림계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 129.0))
            ],
            stations: stations,
            trends: trends
        )

        XCTAssertEqual(summary.matches.count, 2)
        XCTAssertEqual(try XCTUnwrap(summary.matches[0].change), 0.10, accuracy: 0.0001)
        XCTAssertEqual(summary.matches[0].observedAt, "202608221740")
        XCTAssertEqual(try XCTUnwrap(summary.matches[1].change), -0.10, accuracy: 0.0001)
        XCTAssertEqual(summary.stationCount, 2)
        XCTAssertEqual(summary.risingCount, 1)
        XCTAssertEqual(summary.fallingCount, 1)
        XCTAssertEqual(summary.steadyCount, 0)
        XCTAssertEqual(try XCTUnwrap(summary.change.average), 0.0, accuracy: 0.0001)
    }

    func testMatchCarriesEveryWarningLevel() throws {
        let stations = try decodeWaterLevelStations(
            """
            [ { "wlobscd" : "1", "obsnm" : "봉화군(삼계1교)", "addr" : "경상북도",
                "lon" : "128-00-00", "lat" : "36-00-00 ",
                "attwl" : "4.20", "wrnwl" : "5.10", "almwl" : "6.00", "srswl" : "6.88", "pfh" : "6.88" } ]
            """
        )
        let trends = [
            "1": WaterLevelTrend(stationCode: "1", observations: try observations([
                ("202608221740", "2.03", "0.55")
            ]))
        ]

        let summary = RegionSummaryBuilder.waterLevel(
            valleys: [ValleyPoint(name: "석천계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0))],
            stations: stations,
            trends: trends
        )

        let match = try XCTUnwrap(summary.matches.first)
        XCTAssertEqual(match.flowRate, 0.55)
        XCTAssertEqual(match.attentionLevel, 4.20)
        XCTAssertEqual(match.warningLevel, 5.10)
        XCTAssertEqual(match.alertLevel, 6.00)
        XCTAssertEqual(match.seriousLevel, 6.88)
        XCTAssertEqual(match.changeSampleCount, 1)
    }

    func testStationWithoutTrendKeepsMatchWithoutValues() throws {
        let stations = try decodeWaterLevelStations(
            """
            [ { "wlobscd" : "1", "obsnm" : "자료없음", "addr" : "경상북도",
                "lon" : "128-00-00", "lat" : "36-00-00 ", "attwl" : "4.00" } ]
            """
        )

        let summary = RegionSummaryBuilder.waterLevel(
            valleys: [ValleyPoint(name: "빙계계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0))],
            stations: stations,
            trends: [:]
        )

        let match = try XCTUnwrap(summary.matches.first)
        XCTAssertNil(match.waterLevel)
        XCTAssertNil(match.change)
        XCTAssertEqual(summary.steadyCount, 0)
        XCTAssertEqual(summary.change.count, 0)
    }

    // MARK: - 조회 대상 관측소

    func testNearestStationCodesRemovesDuplicates() throws {
        let stations = try decodeWaterLevelStations(
            """
            [ { "wlobscd" : "1", "obsnm" : "공유관측소", "addr" : "경상북도",
                "lon" : "128-00-00", "lat" : "36-00-00 ", "attwl" : "4.00" } ]
            """
        )

        // 두 계곡이 같은 관측소를 쓰면 시계열은 한 번만 받으면 됩니다.
        let codes = RegionSummaryBuilder.nearestStationCodes(
            valleys: [
                ValleyPoint(name: "가", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0)),
                ValleyPoint(name: "나", coordinate: GeoCoordinate(latitude: 36.01, longitude: 128.01)),
                ValleyPoint(name: "먼곳", coordinate: GeoCoordinate(latitude: 33.4, longitude: 126.5))
            ],
            stations: stations
        )

        XCTAssertEqual(codes, ["1"])
    }

    // MARK: - 헬퍼

    private func observations(_ values: [(String, String)]) throws -> [WaterLevelObservationDTO] {
        try observations(values.map { ($0.0, $0.1, " ") })
    }

    private func observations(_ values: [(String, String, String)]) throws -> [WaterLevelObservationDTO] {
        try values.map { observedAt, waterLevel, flowRate in
            let json = #"{ "wlobscd" : "2004604", "ymdhm" : "\#(observedAt)", "wl" : "\#(waterLevel)", "fw" : "\#(flowRate)" }"#
            return try JSONDecoder().decode(WaterLevelObservationDTO.self, from: Data(json.utf8))
        }
    }

    private func decodeWaterLevelStations(_ contentJSON: String) throws -> [WaterLevelStationDTO] {
        let data = Data(#"{ "content" : \#(contentJSON) }"#.utf8)
        return try JSONDecoder().decode(HydrologyResponseDTO<WaterLevelStationDTO>.self, from: data).items
    }
}
