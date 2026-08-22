//
//  ValleyRiskUITests.swift
//  ValleyRiskUITests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest

final class ValleyRiskUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        let app = XCUIApplication()
        app.launch()

        let floatingButton = app.buttons["chatbot-floating-button"]
        XCTAssertTrue(floatingButton.waitForExistence(timeout: 5))

        floatingButton.tap()

        XCTAssertTrue(
            app.buttons["chatbot-close-button"].waitForExistence(timeout: 3),
            "플로팅 버튼을 누르면 챗봇 화면이 표시되어야 합니다."
        )
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
