//
//  TourAPIValleyResponseDTOTests.swift
//  ValleyRiskTests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest
@testable import ValleyRisk

final class TourAPIValleyResponseDTOTests: XCTestCase {
    func testDecodesValleyNameCoordinatesAndDetails() throws {
        let data = Data(
            """
            {
              "response": {
                "header": {
                  "resultCode": "0000",
                  "resultMsg": "OK"
                },
                "body": {
                  "items": {
                    "item": [
                      {
                        "contentid": "123456",
                        "contenttypeid": "12",
                        "title": "테스트계곡",
                        "addr1": "경상북도 청송군",
                        "addr2": "주왕산면 1",
                        "areacode": "35",
                        "sigungucode": "21",
                        "cat1": "A01",
                        "cat2": "A0101",
                        "cat3": "A01010900",
                        "tel": "054-000-0000",
                        "firstimage": "https://example.com/image.jpg",
                        "firstimage2": "https://example.com/thumbnail.jpg",
                        "mapx": "129.123456",
                        "mapy": "36.123456",
                        "mlevel": "6",
                        "createdtime": "20260822120000",
                        "modifiedtime": "20260822130000"
                      }
                    ]
                  },
                  "numOfRows": 100,
                  "pageNo": 1,
                  "totalCount": 1
                }
              }
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(TourAPIValleyResponseDTO.self, from: data)
        let valley = try XCTUnwrap(dto.response.body.items?.item.first)

        XCTAssertEqual(dto.response.header.resultCode, "0000")
        XCTAssertEqual(valley.contentId, "123456")
        XCTAssertEqual(valley.title, "테스트계곡")
        XCTAssertEqual(valley.address, "경상북도 청송군 주왕산면 1")
        XCTAssertEqual(try XCTUnwrap(valley.longitude), 129.123456, accuracy: 0.000001)
        XCTAssertEqual(try XCTUnwrap(valley.latitude), 36.123456, accuracy: 0.000001)
        XCTAssertEqual(valley.firstImage, "https://example.com/image.jpg")
    }

    func testReturnsNilForMissingOrInvalidCoordinates() throws {
        let data = Data(
            """
            {
              "response": {
                "header": {
                  "resultCode": "0000",
                  "resultMsg": "OK"
                },
                "body": {
                  "items": {
                    "item": [
                      {
                        "title": "좌표없는계곡",
                        "mapx": "",
                        "mapy": "not-a-number"
                      }
                    ]
                  },
                  "numOfRows": 100,
                  "pageNo": 1,
                  "totalCount": 1
                }
              }
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(TourAPIValleyResponseDTO.self, from: data)
        let valley = try XCTUnwrap(dto.response.body.items?.item.first)

        XCTAssertNil(valley.longitude)
        XCTAssertNil(valley.latitude)
    }

    func testDecodesEmptyItemsStringAsNoResults() throws {
        let data = Data(
            """
            {
              "response": {
                "header": {
                  "resultCode": "0000",
                  "resultMsg": "OK"
                },
                "body": {
                  "items": "",
                  "numOfRows": 100,
                  "pageNo": 1,
                  "totalCount": 0
                }
              }
            }
            """.utf8
        )

        let dto = try JSONDecoder().decode(TourAPIValleyResponseDTO.self, from: data)

        XCTAssertNil(dto.response.body.items)
        XCTAssertEqual(dto.response.body.totalCount, 0)
    }
}
