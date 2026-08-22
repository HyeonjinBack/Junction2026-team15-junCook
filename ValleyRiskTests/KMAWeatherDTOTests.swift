//
//  KMAWeatherDTOTests.swift
//  ValleyRiskTests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest
@testable import ValleyRisk

final class KMAWeatherDTOTests: XCTestCase {
    func testForecastResponseDecodesObservationAndForecastValues() throws {
        let data = Data(
            """
            {
              "response": {
                "header": { "resultCode": "00", "resultMsg": "NORMAL_SERVICE" },
                "body": {
                  "dataType": "JSON",
                  "items": {
                    "item": [
                      {
                        "baseDate": "20260822",
                        "baseTime": "1400",
                        "category": "RN1",
                        "nx": 89,
                        "ny": 91,
                        "obsrValue": "3.5"
                      },
                      {
                        "baseDate": "20260822",
                        "baseTime": "1330",
                        "category": "PTY",
                        "nx": 89,
                        "ny": 91,
                        "fcstDate": "20260822",
                        "fcstTime": "1500",
                        "fcstValue": "1"
                      }
                    ]
                  },
                  "pageNo": 1,
                  "numOfRows": 1000,
                  "totalCount": 2
                }
              }
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(KMAForecastResponseDTO.self, from: data)
        let items = try XCTUnwrap(dto.response.body?.items.item)

        XCTAssertEqual(items[0].numericValue, 3.5)
        XCTAssertEqual(items[1].value, "1")
        XCTAssertEqual(items[1].forecastTime, "1500")
    }

    func testGridCoordinateParsesLongitudeLatitudeAndGrid() throws {
        let text = """
        # LON LAT X Y
        128.9656199 36.9856165 88 101
        """

        let dto = try KMAHubGridCoordinateDTO(text: text)

        XCTAssertEqual(dto.gridX, 88)
        XCTAssertEqual(dto.gridY, 101)
        XCTAssertEqual(dto.longitude, 128.9656199)
        XCTAssertEqual(dto.latitude, 36.9856165)
    }

    func testASCIIGridReturnsValueAtOneBasedCoordinate() throws {
        let text = """
        # NX NY
        3, 2,=
        1,2,3,=
        4,5,6,=
        """

        let dto = try KMAHubASCIIGridDTO(text: text)

        XCTAssertEqual(dto.value(gridX: 2, gridY: 2), 5)
        XCTAssertNil(dto.value(gridX: 4, gridY: 1))
    }

    func testDimensionlessWeatherGridUsesOfficialDimensionsAndMissingValues() throws {
        var values = Array(repeating: "0.00", count: 149 * 253)
        values[0] = "-99.00"
        values[(115 - 1) * 149 + (94 - 1)] = "28.60"
        let dto = try KMAHubASCIIGridDTO(text: values.joined(separator: ","))

        XCTAssertEqual(dto.xCount, 149)
        XCTAssertEqual(dto.yCount, 253)
        XCTAssertNil(dto.value(gridX: 1, gridY: 1))
        XCTAssertEqual(dto.value(gridX: 94, gridY: 115), 28.6)
    }

    func testRadarMetadataParsesDimensionsTimesAndStationCodes() {
        let text = """
        file = /DATA/RDR/CMP/202608/22/RDR_CMP_HSR_EXT_202608221515.bin.gz
        version = 1
        ptype = 5
        tm = 2026.08.22.15:15:00
        tm_in = 2026.08.22.15:18:12 (생성시각)
        num_stn = 2 (사용된 사이트수)
        nx = 2305 (동서 격자수)
        ny = 2881 (남북 격자수)
        nz = 1 (수직 격자수)
        dxy = 500 (수평격자간격,m)
        num_data = 3 (저장된 자료수)
        ( 0) stn_cd = KSN, tm = 2026.08.22.15:15:00
        ( 1) stn_cd = SBS, tm = 2026.08.22.15:15:00
        """

        let dto = KMARadarMetadataDTO(text: text)

        XCTAssertEqual(dto.observedAt, "2026.08.22.15:15:00")
        XCTAssertEqual(dto.generatedAt, "2026.08.22.15:18:12")
        XCTAssertEqual(dto.stationCount, 2)
        XCTAssertEqual(dto.xCount, 2305)
        XCTAssertEqual(dto.yCount, 2881)
        XCTAssertEqual(dto.horizontalResolutionMeters, 500)
        XCTAssertEqual(dto.stationCodes, ["KSN", "SBS"])
    }

    func testWeatherWarningsFiltersGyeongbuk() {
        let text = """
        # REG_UP REG_UP_KO REG_ID REG_KO TM_FC TM_EF WRN LVL CMD
        11B00000 서울특별시 11B10101 서울 202608221200 202608221300 R 2 1
        11H10000 경상북도 11H10701 울진 202608221210 202608221400 R 3 1
        """

        let dto = KMAWeatherWarningDTO(text: text)

        XCTAssertEqual(dto.warnings.count, 2)
        XCTAssertEqual(dto.gyeongbukWarnings.map(\.regionName), ["울진"])
    }

    func testRequestTimesUseKoreaReleaseRules() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let date = try XCTUnwrap(
            calendar.date(from: DateComponents(
                year: 2026,
                month: 8,
                day: 22,
                hour: 14,
                minute: 20
            ))
        )

        XCTAssertEqual(
            KMARequestTime.latestUltraShortObservation(from: date, calendar: calendar),
            KMARequestTime(date: "20260822", time: "1300")
        )
        XCTAssertEqual(
            KMARequestTime.latestUltraShortForecast(from: date, calendar: calendar),
            KMARequestTime(date: "20260822", time: "1330")
        )
        XCTAssertEqual(
            KMARequestTime.latestTenMinuteGrid(from: date, calendar: calendar),
            KMARequestTime(date: "20260822", time: "1400")
        )
        XCTAssertEqual(
            KMARequestTime.latestRadar(from: date, calendar: calendar),
            KMARequestTime(date: "20260822", time: "1410")
        )
        XCTAssertEqual(
            KMARequestTime.nextHourlyForecast(from: date, calendar: calendar),
            KMARequestTime(date: "20260822", time: "1500")
        )
    }
}
