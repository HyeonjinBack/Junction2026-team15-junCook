//
//  TourAPIEndpointTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

final class TourAPIEndpointTests: XCTestCase {
    func testValleyEndpointBuildsGyeongbukRequest() throws {
        let endpoint = try TourAPIEndpoint.valleys(
            pageNo: 2,
            numOfRows: 50,
            serviceKey: "test-service-key"
        )

        let request = try endpoint.makeURLrequest()
        let query = try queryDictionary(from: request)

        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/B551011/KorService2/areaBasedList2")
        XCTAssertEqual(query["areaCode"], "35")
        XCTAssertEqual(query["cat3"], "A01010900")
        XCTAssertEqual(query["pageNo"], "2")
        XCTAssertEqual(query["numOfRows"], "50")
        XCTAssertEqual(query["serviceKey"], "test-service-key")
    }

    func testEndpointThrowsWhenServiceKeyIsMissing() {
        XCTAssertThrowsError(try TourAPIEndpoint.valleys(serviceKey: nil)) { error in
            guard case NetworkError.invalidAPIKey = error else {
                return XCTFail("Expected invalidAPIKey, got \(error)")
            }
        }
    }

    func testServiceKeyReservedCharactersArePercentEncoded() throws {
        let endpoint = try TourAPIEndpoint.valleys(serviceKey: "abc+def/ghi=")
        let request = try endpoint.makeURLrequest()
        let percentEncodedQuery = try XCTUnwrap(request.url?.query(percentEncoded: true))

        XCTAssertTrue(percentEncodedQuery.contains("serviceKey=abc%2Bdef%2Fghi%3D"))
    }

    private func queryDictionary(from request: URLRequest) throws -> [String: String] {
        let url = try XCTUnwrap(request.url)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))

        return Dictionary(
            uniqueKeysWithValues: (components.queryItems ?? []).compactMap { item in
                item.value.map { (item.name, $0) }
            }
        )
    }
}
