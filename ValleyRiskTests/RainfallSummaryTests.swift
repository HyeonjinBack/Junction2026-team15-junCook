//
//  RainfallSummaryTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 계곡별 강수량 집계 테스트입니다.
final class RainfallSummaryTests: XCTestCase {

    // MARK: - 관측소 흐름

    func testTrendReadsLatestAndAccumulatedRainfall() throws {
        let trend = RainfallTrend(
            stationCode: "10014010",
            observations: try observations([
                ("202608221900", "0.5"),
                ("202608221850", "1.0"),
                ("202608221840", "0.0")
            ])
        )

        XCTAssertEqual(trend.latestRainfall, 0.5)
        XCTAssertEqual(trend.observedAt, "202608221900")
        XCTAssertEqual(try XCTUnwrap(trend.accumulated), 1.5, accuracy: 0.0001)
        XCTAssertEqual(trend.sampleCount, 3)
    }

    func testTrendSortsByObservationTime() throws {
        let trend = RainfallTrend(
            stationCode: "10014010",
            observations: try observations([
                ("202608221840", "0.0"),
                ("202608221900", "0.5"),
                ("202608221850", "1.0")
            ])
        )

        XCTAssertEqual(trend.latestRainfall, 0.5)
        XCTAssertEqual(trend.observedAt, "202608221900")
    }

    func testUnmeasuredStationHasNoAccumulation() {
        // 값이 하나도 없는 관측소가 있어, 누적 0mm와 미관측을 구분해야 합니다.
        let trend = RainfallTrend(stationCode: "10014010", observations: [])

        XCTAssertNil(trend.latestRainfall)
        XCTAssertNil(trend.accumulated)
        XCTAssertEqual(trend.sampleCount, 0)
    }

    func testMeasuredZeroIsNotMissing() throws {
        let trend = RainfallTrend(
            stationCode: "10014010",
            observations: try observations([("202608221900", "0.0"), ("202608221850", "0.0")])
        )

        XCTAssertEqual(trend.latestRainfall, 0.0)
        XCTAssertEqual(trend.accumulated, 0.0)
        XCTAssertEqual(trend.sampleCount, 2)
    }

    func testTrendSkipsBlankMeasurements() throws {
        let trend = RainfallTrend(
            stationCode: "10014010",
            observations: try observations([
                ("202608221900", " "),
                ("202608221850", "2.0")
            ])
        )

        XCTAssertEqual(trend.latestRainfall, 2.0)
        XCTAssertEqual(trend.observedAt, "202608221850")
        XCTAssertEqual(trend.sampleCount, 1)
    }

    // MARK: - 지역 요약

    func testRegionSummaryMatchesValleysAndCountsRain() throws {
        let stations = try decodeRainfallStations(
            """
            [
              { "rfobscd" : "1", "obsnm" : "비오는관측소", "addr" : "경상북도",
                "lon" : "128-00-00", "lat" : "36-00-00 " },
              { "rfobscd" : "2", "obsnm" : "마른관측소", "addr" : "경상북도",
                "lon" : "129-00-00", "lat" : "36-00-00 " }
            ]
            """
        )
        let trends = [
            "1": RainfallTrend(stationCode: "1", observations: try observations([
                ("202608221900", "0.5"), ("202608221850", "1.0")
            ])),
            "2": RainfallTrend(stationCode: "2", observations: try observations([
                ("202608221900", "0.0"), ("202608221850", "0.0")
            ]))
        ]

        let summary = RegionSummaryBuilder.rainfall(
            valleys: [
                ValleyPoint(name: "비계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0)),
                ValleyPoint(name: "마른계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 129.0))
            ],
            stations: stations,
            trends: trends
        )

        XCTAssertEqual(summary.matches.count, 2)
        XCTAssertEqual(summary.matches[0].stationName, "비오는관측소")
        XCTAssertEqual(summary.matches[0].latestRainfall, 0.5)
        XCTAssertEqual(try XCTUnwrap(summary.matches[0].accumulated), 1.5, accuracy: 0.0001)
        XCTAssertEqual(summary.stationCount, 2)
        XCTAssertEqual(summary.matches[0].sampleCount, 2)
        XCTAssertEqual(summary.rainingCount, 1)
        XCTAssertEqual(summary.recentlyRainedCount, 1)
        XCTAssertEqual(try XCTUnwrap(summary.accumulated.average), 0.75, accuracy: 0.0001)
    }

    func testValleyBeyondRadiusIsReported() throws {
        let stations = try decodeRainfallStations(
            """
            [ { "rfobscd" : "1", "obsnm" : "관측소", "addr" : "경상북도",
                "lon" : "128-00-00", "lat" : "36-00-00 " } ]
            """
        )

        let summary = RegionSummaryBuilder.rainfall(
            valleys: [ValleyPoint(name: "먼계곡", coordinate: GeoCoordinate(latitude: 33.4, longitude: 126.5))],
            stations: stations,
            trends: [:]
        )

        XCTAssertTrue(summary.matches.isEmpty)
        XCTAssertEqual(summary.unmatchedValleyNames, ["먼계곡"])
        XCTAssertNil(summary.accumulated.average)
    }

    func testNearestStationCodesWorkForRainfallStations() throws {
        let stations = try decodeRainfallStations(
            """
            [ { "rfobscd" : "1", "obsnm" : "공유관측소", "addr" : "경상북도",
                "lon" : "128-00-00", "lat" : "36-00-00 " } ]
            """
        )

        let codes = RegionSummaryBuilder.nearestStationCodes(
            valleys: [
                ValleyPoint(name: "가", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0)),
                ValleyPoint(name: "나", coordinate: GeoCoordinate(latitude: 36.01, longitude: 128.01))
            ],
            stations: stations
        )

        XCTAssertEqual(codes, ["1"])
    }

    // MARK: - 헬퍼

    private func observations(_ values: [(String, String)]) throws -> [RainfallObservationDTO] {
        try values.map { observedAt, rainfall in
            let json = #"{ "rfobscd" : "10014010", "ymdhm" : "\#(observedAt)", "rf" : "\#(rainfall)" }"#
            return try JSONDecoder().decode(RainfallObservationDTO.self, from: Data(json.utf8))
        }
    }

    private func decodeRainfallStations(_ contentJSON: String) throws -> [RainfallStationDTO] {
        let data = Data(#"{ "content" : \#(contentJSON) }"#.utf8)
        return try JSONDecoder().decode(HydrologyResponseDTO<RainfallStationDTO>.self, from: data).items
    }
}
