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
    func testChatbotOpensFullScreenAndFocusesComposerAfterValleySelection() throws {
        let app = XCUIApplication()
        app.launch()

        let chatButton = app.buttons["chatbot-floating-button"]
        XCTAssertTrue(chatButton.waitForExistence(timeout: 5))

        chatButton.tap()

        XCTAssertTrue(
            app.buttons["chatbot-close-button"].waitForExistence(timeout: 3),
            "챗봇 탭을 누르면 풀스크린 챗봇이 표시되어야 합니다."
        )
        XCTAssertTrue(app.staticTexts["chatbot-welcome-title"].exists)
        XCTAssertTrue(app.textFields["chatbot-input-field"].exists)

        _ = app.scrollViews["chatbot-valley-list"].waitForExistence(timeout: 12)
        attachScreenshot(name: "챗봇 초기 계곡 선택 화면")

        let valleyButton = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'chatbot-valley-'")
        ).firstMatch
        if valleyButton.exists {
            valleyButton.tap()

            XCTAssertTrue(
                app.buttons["chatbot-selected-valley-chip"].waitForExistence(timeout: 2)
            )
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 2))
            attachScreenshot(name: "계곡 선택 캡슐과 키보드 화면")
        }
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }

    private func attachScreenshot(name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
