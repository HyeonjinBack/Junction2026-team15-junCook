//
//  WaterPlayTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 생활안전지도 물놀이관리지역 연동 테스트입니다.
///
/// 픽스처는 2026-08-22 실제 응답에서 그대로 가져왔습니다.
final class WaterPlayTests: XCTestCase {

    // MARK: - 좌표 변환

    func testWebMercatorConvertsToWGS84() {
        // 하옥계곡(경상북도 포항시 죽장면 하옥리) 실제 응답 좌표입니다.
        let coordinate = WebMercatorConverter.coordinate(x: 14386367.9, y: 4337846.857)

        XCTAssertEqual(coordinate.latitude, 36.2701, accuracy: 0.0005)
        XCTAssertEqual(coordinate.longitude, 129.2349, accuracy: 0.0005)
    }

    // MARK: - 응답 디코딩

    func testResponseDecodesAreasAndTotalCount() throws {
        let dto = try decodeResponse(
            """
            {
              "paginationInfo" : { "currentPageNo" : 1 },
              "result" : [ {
                "OBJT_ID" : 1278,
                "PLC_NM" : "하옥계곡",
                "MANAGEMENT" : "위험지역",
                "PLC_TYPE" : "계곡",
                "ADRES" : "경상북도 포항시 죽장면 하옥리 산301",
                "WTRPLAY_SE" : "300",
                "WATER_DEEP" : "3",
                "WATER_AVG" : "1",
                "YEAR_VISIT" : "",
                "X" : 14386367.9,
                "Y" : 4337846.857
              } ],
              "totalCount" : 240
            }
            """
        )

        XCTAssertEqual(dto.totalCount, 240)

        let area = try XCTUnwrap(dto.result.first)
        XCTAssertEqual(area.id, 1278)
        XCTAssertEqual(area.name, "하옥계곡")
        XCTAssertEqual(area.placeType, "계곡")
        XCTAssertEqual(area.averageDepth, 1)
        XCTAssertEqual(area.maximumDepth, 3)
        XCTAssertTrue(area.isDangerZone)
        XCTAssertEqual(try XCTUnwrap(area.coordinate).latitude, 36.2701, accuracy: 0.0005)
    }

    func testBlankDepthBecomesNil() throws {
        let dto = try decodeResponse(
            """
            {
              "result" : [ {
                "OBJT_ID" : 1, "PLC_NM" : "무명", "MANAGEMENT" : "일반지역",
                "WATER_DEEP" : "", "WATER_AVG" : " ", "X" : 14386367.9, "Y" : 4337846.857
              } ],
              "totalCount" : 1
            }
            """
        )

        let area = try XCTUnwrap(dto.result.first)
        XCTAssertNil(area.averageDepth)
        XCTAssertNil(area.maximumDepth)
        XCTAssertFalse(area.isDangerZone)
    }

    // MARK: - 엔드포인트

    func testManagedAreaEndpointSendsFormEncodedBody() throws {
        let endpoint = WaterPlayEndpoint.managedAreas(sidoName: "경상북도", pageIndex: 3, totalCount: 240)
        let request = try endpoint.makeURLrequest()

        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(
            request.url?.absoluteString,
            "https://www.safemap.go.kr/wtrPlay/getSearchList.json"
        )
        // 한글 파라미터는 charset을 밝혀야만 서버가 알아듣습니다.
        XCTAssertEqual(
            request.value(forHTTPHeaderField: "Content-Type"),
            "application/x-www-form-urlencoded; charset=UTF-8"
        )

        let fields = try formFields(from: XCTUnwrap(request.httpBody))
        XCTAssertEqual(fields["sidoNm"], "경상북도")
        XCTAssertEqual(fields["pageIndex"], "3")
        XCTAssertEqual(fields["totalCount"], "240")
        XCTAssertEqual(fields["sggNm"], "")
    }

    func testJSONEndpointKeepsApplicationJSONContentType() throws {
        let request = try TourAPIEndpoint.valleys(serviceKey: "key").makeURLrequest()

        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    // MARK: - 계곡 매칭

    func testMatchesValleyToNearestWaterPlayArea() throws {
        let areas = try decodeResponse(
            """
            {
              "result" : [
                { "OBJT_ID" : 1, "PLC_NM" : "하옥계곡", "MANAGEMENT" : "위험지역", "PLC_TYPE" : "계곡",
                  "WATER_DEEP" : "3", "WATER_AVG" : "1", "X" : 14386367.9, "Y" : 4337846.857 },
                { "OBJT_ID" : 2, "PLC_NM" : "먼지점", "MANAGEMENT" : "일반지역", "PLC_TYPE" : "하천",
                  "WATER_DEEP" : "2", "WATER_AVG" : "1", "X" : 14000000.0, "Y" : 4200000.0 }
              ],
              "totalCount" : 2
            }
            """
        ).result

        let matches = RegionSummaryBuilder.waterPlay(
            valleys: [
                ValleyPoint(name: "하옥계곡", coordinate: GeoCoordinate(latitude: 36.2733, longitude: 129.2426)),
                ValleyPoint(name: "관측소없는계곡", coordinate: GeoCoordinate(latitude: 33.4, longitude: 126.5))
            ],
            areas: areas
        )

        XCTAssertEqual(matches.count, 1)
        let match = try XCTUnwrap(matches.first)
        XCTAssertEqual(match.valleyName, "하옥계곡")
        XCTAssertEqual(match.areaName, "하옥계곡")
        XCTAssertEqual(match.averageDepth, 1)
        XCTAssertEqual(match.maximumDepth, 3)
        XCTAssertTrue(match.isDangerZone)
        XCTAssertLessThan(match.distance, 1.5)
    }

    func testWaterPlaySummaryAveragesShallowAndDeepDepths() {
        let matches = [
            ValleyWaterPlay(valleyName: "가", areaName: "가", placeType: "계곡", distance: 0.1,
                            averageDepth: 1, maximumDepth: 3, isDangerZone: true),
            ValleyWaterPlay(valleyName: "나", areaName: "나", placeType: "계곡", distance: 0.2,
                            averageDepth: 2, maximumDepth: 4, isDangerZone: false),
            ValleyWaterPlay(valleyName: "다", areaName: "다", placeType: "계곡", distance: 0.3,
                            averageDepth: nil, maximumDepth: nil, isDangerZone: false)
        ]

        let summary = RegionSummaryBuilder.waterPlaySummary(matches: matches)

        XCTAssertEqual(summary.averageDepth.average, 1.5)
        XCTAssertEqual(summary.maximumDepth.average, 3.5)
        XCTAssertEqual(summary.dangerZoneCount, 1)
        XCTAssertEqual(summary.matches.count, 3)
        // 평균은 얕은데 최대가 성인 키를 넘는 곳입니다.
        XCTAssertEqual(summary.deceptiveCount, 1)
    }

    // MARK: - 헬퍼

    private func decodeResponse(_ json: String) throws -> WaterPlayResponseDTO {
        try JSONDecoder().decode(WaterPlayResponseDTO.self, from: Data(json.utf8))
    }

    private func formFields(from body: Data) throws -> [String: String] {
        let text = try XCTUnwrap(String(data: body, encoding: .utf8))

        return text.split(separator: "&").reduce(into: [String: String]()) { result, pair in
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard let name = parts.first?.removingPercentEncoding else { return }
            result[name] = parts.count > 1 ? (parts[1].removingPercentEncoding ?? "") : ""
        }
    }
}
