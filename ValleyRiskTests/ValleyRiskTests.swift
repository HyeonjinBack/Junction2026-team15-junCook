//
//  ValleyRiskTests.swift
//  ValleyRiskTests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest
@testable import ValleyRisk

final class ValleyRiskTests: XCTestCase {
    func testAppConfigurationReturnsConfiguredValue() {
        let infoDictionary: [String: Any] = [
            AppConfiguration.Key.tourAPIServiceKey.rawValue: "tour-api-key"
        ]

        let value = AppConfiguration.value(
            for: .tourAPIServiceKey,
            infoDictionary: infoDictionary
        )

        XCTAssertEqual(value, "tour-api-key")
    }

    func testAppConfigurationReturnsNilForMissingValue() {
        let value = AppConfiguration.value(
            for: .tourAPIServiceKey,
            infoDictionary: [:]
        )

        XCTAssertNil(value)
    }

    func testAppConfigurationReturnsNilForUnexpandedBuildSetting() {
        let infoDictionary: [String: Any] = [
            AppConfiguration.Key.tourAPIServiceKey.rawValue: "$(TOUR_API_SERVICE_KEY)"
        ]

        let value = AppConfiguration.value(
            for: .tourAPIServiceKey,
            infoDictionary: infoDictionary
        )

        XCTAssertNil(value)
    }

    func testTourAPIServiceKeyDecodesEncodedValue() {
        let infoDictionary: [String: Any] = [
            AppConfiguration.Key.tourAPIServiceKey.rawValue: "abc%2Bdef%2Fghi%3D"
        ]

        let decodedKey = AppConfiguration.tourAPIServiceKey(in: infoDictionary)

        XCTAssertEqual(decodedKey, "abc+def/ghi=")
    }
}
