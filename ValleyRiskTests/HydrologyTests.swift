//
//  HydrologyTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 한강홍수통제소 표준수문DB 연동 테스트입니다.
///
/// 픽스처는 2026-08-22 실제 응답에서 그대로 가져왔습니다.
final class HydrologyTests: XCTestCase {

    // MARK: - 관측 자료 디코딩

    func testWaterLevelObservationDecodesNumericValues() throws {
        let data = Data(
            """
            {
              "links" : [ { "rel" : "self", "href" : "https://api.hrfco.go.kr" } ],
              "content" : [ {
                "wlobscd" : "2401633",
                "ymdhm" : "202608221540",
                "wl" : "1.80",
                "fw" : "0.00",
                "links" : [ ]
              } ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<WaterLevelObservationDTO>.self,
            from: data
        )
        let items = try dto.items

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].stationCode, "2401633")
        XCTAssertEqual(items[0].observedAt, "202608221540")
        XCTAssertEqual(items[0].waterLevel, 1.80)
        XCTAssertEqual(items[0].flowRate, 0.0)
    }

    func testBlankMeasurementBecomesNil() throws {
        let data = Data(
            """
            {
              "content" : [ {
                "wlobscd" : "1001602",
                "ymdhm" : "202608221540",
                "wl" : "1.65",
                "fw" : " ",
                "links" : [ ]
              } ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<WaterLevelObservationDTO>.self,
            from: data
        )
        let item = try XCTUnwrap(try dto.items.first)

        XCTAssertEqual(item.waterLevel, 1.65)
        XCTAssertNil(item.flowRate)
    }

    func testRainfallObservationDecodesNumericValue() throws {
        let data = Data(
            """
            {
              "content" : [ {
                "rfobscd" : "10014010",
                "ymdhm" : "202608221540",
                "rf" : "0.0",
                "links" : [ ]
              } ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<RainfallObservationDTO>.self,
            from: data
        )
        let item = try XCTUnwrap(try dto.items.first)

        XCTAssertEqual(item.stationCode, "10014010")
        XCTAssertEqual(item.rainfall, 0.0)
    }

    // MARK: - 본문 레벨 응답 규약

    func testResponseSkipsNullContentElements() throws {
        // dam/info 응답에는 null 원소가 섞여 내려옵니다.
        let data = Data(
            """
            {
              "content" : [
                null,
                {
                  "rfobscd" : "10014010",
                  "ymdhm" : "202608221540",
                  "rf" : "0.0",
                  "links" : [ ]
                },
                null
              ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<RainfallObservationDTO>.self,
            from: data
        )

        XCTAssertEqual(try dto.items.count, 1)
    }

    func testAuthenticationFailureCodeThrowsInvalidAPIKey() throws {
        // 인증에 실패해도 HTTP 200으로 내려오므로 본문에서 판정해야 합니다.
        let data = Data(
            """
            {
              "code" : "940",
              "message" : "API 인증에 실패 하였습니다. 접속 DNS, IP를 확인하세요.",
              "links" : [ ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<WaterLevelObservationDTO>.self,
            from: data
        )

        XCTAssertThrowsError(try dto.items) { error in
            guard case NetworkError.invalidAPIKey = error else {
                return XCTFail("Expected invalidAPIKey, got \(error)")
            }
        }
    }

    func testNoDataCodeReturnsEmptyItems() throws {
        // 홍수예보 발령이 없으면 990으로 내려옵니다. 오류가 아닙니다.
        let data = Data(
            """
            {
              "code" : "990",
              "message" : "검색된 자료가 없습니다. 요청 내용이 잘못 되었거나 결과 자료가 없습니다.",
              "links" : [ ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<FloodForecastDTO>.self,
            from: data
        )

        XCTAssertEqual(try dto.items, [])
    }

    func testUnknownCodeThrowsRequestFailed() throws {
        let data = Data(
            """
            { "code" : "404", "message" : "(찾을 수 없음)", "links" : [ ] }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<WaterLevelObservationDTO>.self,
            from: data
        )

        XCTAssertThrowsError(try dto.items) { error in
            guard case HydrologyAPIError.requestFailed(let code, _) = error else {
                return XCTFail("Expected requestFailed, got \(error)")
            }
            XCTAssertEqual(code, "404")
        }
    }

    // MARK: - 관측소 제원

    func testStationDecodesDegreeMinuteSecondCoordinates() throws {
        let data = Data(
            """
            {
              "content" : [ {
                "wlobscd" : "2001615",
                "agcnm" : "기후에너지환경부",
                "obsnm" : "봉화군(대현교)",
                "addr" : "경상북도 봉화군",
                "etcaddr" : " ",
                "lon" : "129-02-39",
                "lat" : "37-03-50 ",
                "gdt" : "511.589",
                "attwl" : "5.5",
                "wrnwl" : "6.5",
                "almwl" : "7.2",
                "srswl" : "8.02",
                "pfh" : "6",
                "fstnyn" : "N",
                "links" : [ ]
              } ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<WaterLevelStationDTO>.self,
            from: data
        )
        let station = try XCTUnwrap(try dto.items.first)

        // lat 값 끝의 공백까지 포함해 그대로 내려옵니다.
        XCTAssertEqual(try XCTUnwrap(station.coordinate).latitude, 37.0638889, accuracy: 0.0000001)
        XCTAssertEqual(try XCTUnwrap(station.coordinate).longitude, 129.0441667, accuracy: 0.0000001)
        XCTAssertEqual(station.name, "봉화군(대현교)")
        XCTAssertEqual(station.attentionLevel, 5.5)
        XCTAssertEqual(station.warningLevel, 6.5)
        XCTAssertEqual(station.alertLevel, 7.2)
        XCTAssertEqual(station.seriousLevel, 8.02)
    }

    func testCoordinateAcceptsSixtySecondValue() throws {
        // 실제 제원에 "36-52-60" 처럼 초가 60인 값이 존재합니다.
        XCTAssertEqual(
            try XCTUnwrap(HydrologyCoordinateParser.degrees(from: "36-52-60 ")),
            36.8833333,
            accuracy: 0.0000001
        )
    }

    func testCoordinateRejectsMalformedValue() {
        XCTAssertNil(HydrologyCoordinateParser.degrees(from: " "))
        XCTAssertNil(HydrologyCoordinateParser.degrees(from: "129-02"))
        XCTAssertNil(HydrologyCoordinateParser.degrees(from: "abc-de-fg"))
    }

    func testStationWarningLevelsIgnoreBlankAndZero() throws {
        let data = Data(
            """
            {
              "content" : [ {
                "wlobscd" : "2001630",
                "obsnm" : "봉화군(임기리)",
                "addr" : "경상북도 봉화군",
                "lon" : "129-00-04",
                "lat" : "36-52-60 ",
                "attwl" : " ",
                "wrnwl" : "0",
                "almwl" : "0",
                "srswl" : " ",
                "pfh" : " ",
                "links" : [ ]
              } ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<WaterLevelStationDTO>.self,
            from: data
        )
        let station = try XCTUnwrap(try dto.items.first)

        XCTAssertNil(station.attentionLevel)
        XCTAssertNil(station.warningLevel, "0은 미설정을 의미하므로 nil이어야 합니다")
        XCTAssertNil(station.alertLevel)
        XCTAssertNil(station.seriousLevel)
        XCTAssertFalse(station.hasWarningLevels)
    }

    func testStationIdentifiesGyeongbukAddress() throws {
        let data = Data(
            """
            {
              "content" : [
                { "rfobscd" : "20014010", "obsnm" : "현동", "addr" : "경상북도 봉화군",
                  "lon" : "129-00-02", "lat" : "36-56-28 ", "links" : [ ] },
                { "rfobscd" : "10014010", "obsnm" : "평창군(월정분교)", "addr" : "강원특별자치도 평창군",
                  "lon" : "128-35-57", "lat" : "37-42-34 ", "links" : [ ] }
              ]
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<RainfallStationDTO>.self,
            from: data
        )
        let stations = try dto.items

        XCTAssertTrue(stations[0].isGyeongbuk)
        XCTAssertFalse(stations[1].isGyeongbuk)
    }

    // MARK: - Endpoint

    func testStationListEndpointBuildsInfoPath() throws {
        let endpoint = try HydrologyEndpoint.stationList(.waterLevel, serviceKey: "test-key")
        let request = try endpoint.makeURLrequest()

        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.host, "api.hrfco.go.kr")
        XCTAssertEqual(request.url?.path, "/test-key/waterlevel/info.json")
    }

    func testLatestObservationEndpointOmitsStationCode() throws {
        let endpoint = try HydrologyEndpoint.latestObservations(
            .rainfall,
            timeUnit: .tenMinutes,
            serviceKey: "test-key"
        )

        XCTAssertEqual(
            try endpoint.makeURLrequest().url?.path,
            "/test-key/rainfall/list/10M.json"
        )
    }

    func testObservationEndpointBuildsStationAndRangePath() throws {
        let stationOnly = try HydrologyEndpoint.observations(
            .waterLevel,
            stationCode: "2001640",
            timeUnit: .tenMinutes,
            serviceKey: "test-key"
        )

        XCTAssertEqual(
            try stationOnly.makeURLrequest().url?.path,
            "/test-key/waterlevel/list/10M/2001640.json"
        )

        let ranged = try HydrologyEndpoint.observations(
            .waterLevel,
            stationCode: "2001640",
            timeUnit: .tenMinutes,
            from: KMARequestTime(date: "20260822", time: "1440"),
            to: KMARequestTime(date: "20260822", time: "1540"),
            serviceKey: "test-key"
        )

        XCTAssertEqual(
            try ranged.makeURLrequest().url?.path,
            "/test-key/waterlevel/list/10M/2001640/202608221440/202608221540.json"
        )
    }

    func testFloodForecastEndpointBuildsListPath() throws {
        let endpoint = try HydrologyEndpoint.floodForecasts(serviceKey: "test-key")

        XCTAssertEqual(
            try endpoint.makeURLrequest().url?.path,
            "/test-key/fldfct/list.json"
        )
    }

    func testEndpointThrowsWhenServiceKeyIsMissing() {
        XCTAssertThrowsError(try HydrologyEndpoint.stationList(.waterLevel, serviceKey: nil)) { error in
            guard case NetworkError.invalidAPIKey = error else {
                return XCTFail("Expected invalidAPIKey, got \(error)")
            }
        }

        XCTAssertThrowsError(try HydrologyEndpoint.stationList(.waterLevel, serviceKey: "")) { error in
            guard case NetworkError.invalidAPIKey = error else {
                return XCTFail("Expected invalidAPIKey, got \(error)")
            }
        }
    }

    // MARK: - 최근접 관측소 매칭

    func testNearestStationMatchesValleyToObservatory() throws {
        // 고선계곡(구마계곡)에서 가장 가까운 수위관측소는 봉화군(제1현동교)이고 약 5.8km 떨어져 있습니다.
        let valley = GeoCoordinate(latitude: 36.9856165488, longitude: 128.9656199369)
        let stations = try decodeWaterLevelStations(
            """
            { "wlobscd" : "2001640", "obsnm" : "봉화군(제1현동교)", "addr" : "경상북도 봉화군",
              "lon" : "129-00-02", "lat" : "36-56-28 ", "attwl" : "2.7", "wrnwl" : "3.9",
              "almwl" : "5", "srswl" : "6.23", "links" : [ ] },
            { "wlobscd" : "1001602", "obsnm" : "평창군(송정교)", "addr" : "강원특별자치도 평창군",
              "lon" : "128-33-04", "lat" : "37-37-27 ", "links" : [ ] }
            """
        )

        let match = try XCTUnwrap(NearestStationFinder.nearest(to: valley, in: stations))

        XCTAssertEqual(match.station.code, "2001640")
        XCTAssertEqual(match.distance, 5.84, accuracy: 0.05)
    }

    func testNearestStationReturnsNilBeyondMaximumDistance() throws {
        let valley = GeoCoordinate(latitude: 36.9856165488, longitude: 128.9656199369)
        let stations = try decodeWaterLevelStations(
            """
            { "wlobscd" : "1001602", "obsnm" : "평창군(송정교)", "addr" : "강원특별자치도 평창군",
              "lon" : "128-33-04", "lat" : "37-37-27 ", "links" : [ ] }
            """
        )

        XCTAssertNil(
            NearestStationFinder.nearest(to: valley, in: stations, maximumDistance: 10)
        )
    }

    func testNearestStationSkipsStationsWithoutCoordinates() throws {
        let valley = GeoCoordinate(latitude: 36.9856165488, longitude: 128.9656199369)
        let stations = try decodeWaterLevelStations(
            """
            { "wlobscd" : "9999999", "obsnm" : "좌표없음", "addr" : "경상북도",
              "lon" : " ", "lat" : " ", "links" : [ ] },
            { "wlobscd" : "2001640", "obsnm" : "봉화군(제1현동교)", "addr" : "경상북도 봉화군",
              "lon" : "129-00-02", "lat" : "36-56-28 ", "links" : [ ] }
            """
        )

        let match = try XCTUnwrap(NearestStationFinder.nearest(to: valley, in: stations))

        XCTAssertEqual(match.station.code, "2001640")
    }

    // MARK: - Helper

    private func decodeWaterLevelStations(_ contentJSON: String) throws -> [WaterLevelStationDTO] {
        let data = Data("{ \"content\" : [ \(contentJSON) ] }".utf8)
        let dto = try JSONDecoder().decode(
            HydrologyResponseDTO<WaterLevelStationDTO>.self,
            from: data
        )
        return try dto.items
    }
}
