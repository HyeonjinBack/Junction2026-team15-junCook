//
//  RegionSummaryTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 경상북도 계곡 전체를 한 줄로 요약하는 계산 로직 테스트입니다.
///
/// 격자 좌표 기댓값은 2026-08-22 기상청 APIHub 좌표변환 응답에서 그대로 가져왔습니다.
final class RegionSummaryTests: XCTestCase {

    // MARK: - 격자 변환

    func testGridConverterMatchesAPIHubResponse() {
        let cases: [(name: String, latitude: Double, longitude: Double, gridX: Int, gridY: Int)] = [
            ("고선계곡", 36.9856165488, 128.9656199369, 94, 115),
            ("대가천계곡", 35.8286229428, 128.1970878425, 82, 89),
            ("불영계곡", 36.9660700942, 129.3205333899, 101, 115)
        ]

        for testCase in cases {
            let grid = KMAGridConverter.grid(
                latitude: testCase.latitude,
                longitude: testCase.longitude
            )

            XCTAssertEqual(grid.gridX, testCase.gridX, testCase.name)
            XCTAssertEqual(grid.gridY, testCase.gridY, testCase.name)
        }
    }

    // MARK: - 측정값 요약

    func testMeasurementSummaryIgnoresMissingValues() {
        let summary = MeasurementSummary(values: [25.2, nil, 30.1, nil, 32.1])

        XCTAssertEqual(summary.count, 3)
        XCTAssertEqual(try XCTUnwrap(summary.average), 29.133, accuracy: 0.001)
        XCTAssertEqual(summary.minimum, 25.2)
        XCTAssertEqual(summary.maximum, 32.1)
    }

    func testMeasurementSummaryWithoutValuesHasNoAverage() {
        let summary = MeasurementSummary(values: [nil, nil])

        XCTAssertEqual(summary.count, 0)
        XCTAssertNil(summary.average)
        XCTAssertNil(summary.minimum)
        XCTAssertNil(summary.maximum)
    }

    // MARK: - 강수형태

    func testPrecipitationSummaryPicksMostFrequentType() {
        let summary = PrecipitationSummary(codes: [0, 0, 0, 1, 1])

        XCTAssertEqual(summary.dominant, PrecipitationType.none)
        XCTAssertEqual(summary.precipitatingCount, 2)
        XCTAssertEqual(summary.count, 5)
    }

    func testPrecipitationSummaryBreaksTieTowardMoreSevereType() {
        let summary = PrecipitationSummary(codes: [0, 1])

        XCTAssertEqual(summary.dominant, .rain)
    }

    func testPrecipitationSummaryDropsUnknownCode() {
        let summary = PrecipitationSummary(codes: [0, 9, nil])

        XCTAssertEqual(summary.count, 1)
        XCTAssertEqual(summary.dominant, PrecipitationType.none)
    }

    // MARK: - 기상 요약

    func testWeatherSamplesReadGridAtConvertedCoordinate() throws {
        let grid = try KMAHubASCIIGridDTO(text: "3 2\n1.0 2.0 3.0\n4.0 5.0 -99.0")
        let samples = RegionSummaryBuilder.weatherSamples(
            valleys: [ValleyPoint(name: "테스트계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0))],
            temperatureGrid: grid,
            windSpeedGrid: nil,
            precipitationGrid: nil
        )

        let sample = try XCTUnwrap(samples.first)
        XCTAssertEqual(sample.valleyName, "테스트계곡")
        // 격자 범위를 벗어난 좌표라 값이 없고, 격자를 못 받은 항목도 값이 없습니다.
        XCTAssertNil(sample.temperature)
        XCTAssertNil(sample.windSpeed)
        XCTAssertNil(sample.precipitationCode)
    }

    func testWeatherSummaryAveragesSamples() throws {
        let samples = [
            WeatherGridSample(valleyName: "가", gridX: 1, gridY: 1, temperature: 25.2, windSpeed: 1.2, precipitationCode: 0),
            WeatherGridSample(valleyName: "나", gridX: 2, gridY: 1, temperature: 30.2, windSpeed: nil, precipitationCode: 1),
            WeatherGridSample(valleyName: "다", gridX: 3, gridY: 1, temperature: nil, windSpeed: 3.0, precipitationCode: 1)
        ]

        let summary = RegionSummaryBuilder.weather(samples: samples)

        XCTAssertEqual(summary.pointCount, 3)
        XCTAssertEqual(try XCTUnwrap(summary.temperature.average), 27.7, accuracy: 0.001)
        XCTAssertEqual(summary.temperature.count, 2)
        XCTAssertEqual(try XCTUnwrap(summary.windSpeed.average), 2.1, accuracy: 0.001)
        XCTAssertEqual(summary.precipitation.dominant, .rain)
        XCTAssertEqual(summary.precipitation.precipitatingCount, 2)
    }

    // MARK: - 수위 요약

    func testWaterLevelSummaryMatchesNearestStationAndAverages() throws {
        let stations = try decodeWaterLevelStations(
            """
            [
              {
                "wlobscd" : "2018690",
                "obsnm" : "봉화군(삼계1교)",
                "addr" : "경상북도 봉화군 봉화읍",
                "lon" : "128-43-56",
                "lat" : "36-53-31 ",
                "attwl" : "4.20",
                "wrnwl" : "5.00",
                "almwl" : "5.60",
                "srswl" : "6.20"
              },
              {
                "wlobscd" : "2012690",
                "obsnm" : "성주군(화죽교)",
                "addr" : "경상북도 성주군 수륜면",
                "lon" : "128-11-24",
                "lat" : "35-49-11 ",
                "attwl" : "1.90",
                "wrnwl" : "2.50",
                "almwl" : "3.00",
                "srswl" : "3.50"
              }
            ]
            """
        )
        let trends = [
            "2018690": trend(stationCode: "2018690", waterLevel: "2.03"),
            "2012690": trend(stationCode: "2012690", waterLevel: "1.24")
        ]
        let valleys = [
            ValleyPoint(name: "석천계곡", coordinate: GeoCoordinate(latitude: 36.8926, longitude: 128.7311)),
            ValleyPoint(name: "포천계곡", coordinate: GeoCoordinate(latitude: 35.8228, longitude: 128.1979))
        ]

        let summary = RegionSummaryBuilder.waterLevel(
            valleys: valleys,
            stations: stations,
            trends: trends
        )

        XCTAssertEqual(summary.matches.count, 2)
        XCTAssertTrue(summary.unmatchedValleyNames.isEmpty)
        XCTAssertEqual(summary.matches[0].stationName, "봉화군(삼계1교)")
        XCTAssertEqual(summary.matches[0].waterLevel, 2.03)
        XCTAssertEqual(summary.matches[1].stationName, "성주군(화죽교)")
        XCTAssertEqual(try XCTUnwrap(summary.level.average), 1.635, accuracy: 0.001)
        // 2.03/4.20 = 0.4833, 1.24/1.90 = 0.6526
        XCTAssertEqual(try XCTUnwrap(summary.attentionRatio.average), 0.568, accuracy: 0.001)
    }

    func testWaterLevelSummaryReportsValleyBeyondRadius() throws {
        let stations = try decodeWaterLevelStations(
            """
            [ { "wlobscd" : "2018690", "obsnm" : "봉화군(삼계1교)", "addr" : "경상북도 봉화군",
                "lon" : "128-43-56", "lat" : "36-53-31 ", "attwl" : "4.20" } ]
            """
        )

        let summary = RegionSummaryBuilder.waterLevel(
            valleys: [ValleyPoint(name: "먼계곡", coordinate: GeoCoordinate(latitude: 33.4, longitude: 126.5))],
            stations: stations,
            trends: [:]
        )

        XCTAssertTrue(summary.matches.isEmpty)
        XCTAssertEqual(summary.unmatchedValleyNames, ["먼계곡"])
        XCTAssertNil(summary.level.average)
    }

    func testWaterLevelSummaryIgnoresUnsetAttentionLevel() throws {
        let stations = try decodeWaterLevelStations(
            """
            [ { "wlobscd" : "2018690", "obsnm" : "영덕군(대지리)", "addr" : "경상북도 영덕군",
                "lon" : "128-43-56", "lat" : "36-53-31 ", "attwl" : "0" } ]
            """
        )
        let trends = ["2018690": trend(stationCode: "2018690", waterLevel: "0.44")]

        let summary = RegionSummaryBuilder.waterLevel(
            valleys: [ValleyPoint(name: "옥계계곡", coordinate: GeoCoordinate(latitude: 36.8926, longitude: 128.7311))],
            stations: stations,
            trends: trends
        )

        let match = try XCTUnwrap(summary.matches.first)
        XCTAssertEqual(match.waterLevel, 0.44)
        XCTAssertNil(match.attentionRatio)
        XCTAssertEqual(summary.level.count, 1)
        XCTAssertEqual(summary.attentionRatio.count, 0)
    }

    // MARK: - 헬퍼

    private func decodeWaterLevelStations(_ contentJSON: String) throws -> [WaterLevelStationDTO] {
        let data = Data(#"{ "content" : \#(contentJSON) }"#.utf8)
        let dto = try JSONDecoder().decode(HydrologyResponseDTO<WaterLevelStationDTO>.self, from: data)
        return try dto.items
    }

    /// 관측 한 건짜리 시계열입니다. 변화량 없이 최신값만 필요한 테스트에 씁니다.
    private func trend(stationCode: String, waterLevel: String) -> WaterLevelTrend {
        let data = Data(
            #"{ "wlobscd" : "\#(stationCode)", "ymdhm" : "202608221710", "wl" : "\#(waterLevel)", "fw" : " " }"#.utf8
        )
        let observation = try? JSONDecoder().decode(WaterLevelObservationDTO.self, from: data)

        return WaterLevelTrend(
            stationCode: stationCode,
            observations: [observation].compactMap { $0 }
        )
    }
}
