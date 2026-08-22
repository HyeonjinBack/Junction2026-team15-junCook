//
//  RiskChatAnswerServiceTests.swift
//  ValleyRiskTests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest
@testable import ValleyRisk

@MainActor
final class RiskChatAnswerServiceTests: XCTestCase {
    func testSelectedValleyQuestionSendsStructuredMetadataAndSystemInstruction() async throws {
        let snapshot = makeSnapshot()
        var capturedRequest: URLRequest?
        let chatService = GeminiChatService(apiKey: "test-key") { request in
            capturedRequest = request
            return try self.response(output: "고선계곡의 기온은 22℃입니다.")
        }
        let matcher = try matcher(output: """
        {"scope":"in_domain","matched_valley_id":"valley-1","intents":["temperature"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
        """)
        let service = RiskChatAnswerService(chatService: chatService, matcher: matcher)

        let answer = try await service.answer(
            question: "기온 알려줘",
            snapshots: [snapshot],
            selectedSnapshot: snapshot,
            previousIntents: [.precipitationType]
        )

        XCTAssertEqual(answer.text, "고선계곡의 기온은 22℃입니다.")
        XCTAssertEqual(answer.valleyID, snapshot.valley.id)
        XCTAssertEqual(answer.snapshotID, snapshot.snapshotID)
        XCTAssertEqual(answer.intents, [.temperature])
        XCTAssertEqual(answer.matchSource, .gemini)

        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-goog-api-key"), "test-key")
        let requestJSON = try requestJSON(from: request)
        XCTAssertEqual(requestJSON["model"] as? String, "gemini-3.6-flash")
        XCTAssertEqual(requestJSON["store"] as? Bool, false)

        let instruction = try XCTUnwrap(requestJSON["system_instruction"] as? String)
        XCTAssertTrue(instruction.contains("관측소 기준 수위이며 계곡의 실제 수심이 아니다"))
        XCTAssertTrue(instruction.contains("오래된 정보라 현재 상태를 확인할 수 없다고"))
        XCTAssertTrue(instruction.contains("안전 여부"))

        let input = try XCTUnwrap(requestJSON["input"] as? String)
        let inputJSON = try inputJSON(from: input)
        XCTAssertEqual(inputJSON["user_question"] as? String, "기온 알려줘")
        XCTAssertEqual(inputJSON["previous_intents"] as? [String], ["precipitationType"])
        let riskSnapshot = try XCTUnwrap(
            inputJSON["selected_risk_snapshot"] as? [String: Any]
        )
        XCTAssertEqual(riskSnapshot["snapshot_id"] as? String, snapshot.snapshotID)
        let valley = try XCTUnwrap(riskSnapshot["valley"] as? [String: Any])
        XCTAssertEqual(valley["id"] as? String, snapshot.valley.id)
        XCTAssertEqual(valley["name"] as? String, snapshot.valley.name)
        XCTAssertNil(inputJSON["available_valleys"])

        let generationConfig = try XCTUnwrap(
            requestJSON["generation_config"] as? [String: Any]
        )
        XCTAssertEqual(generationConfig["thinking_level"] as? String, "low")
        XCTAssertEqual(generationConfig["max_output_tokens"] as? Int, 1_024)
        XCTAssertEqual(generationConfig["temperature"] as? Double, 0.2)
    }

    func testUnselectedNamedValleyUsesThatValleyMetadataInsteadOfFirstSnapshot() async throws {
        let first = makeSnapshot(
            snapshotID: "snapshot-1",
            valleyID: "valley-1",
            valleyName: "고선계곡",
            temperature: 11
        )
        let named = makeSnapshot(
            snapshotID: "snapshot-2",
            valleyID: "valley-2",
            valleyName: "문경계곡",
            temperature: 27
        )
        var capturedRequest: URLRequest?
        let chatService = GeminiChatService(apiKey: "test-key") { request in
            capturedRequest = request
            return try self.response(output: "문경계곡의 기온은 27℃입니다.")
        }
        let matcher = try matcher(output: """
        {"scope":"in_domain","matched_valley_id":"valley-2","intents":["temperature"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
        """)
        let service = RiskChatAnswerService(chatService: chatService, matcher: matcher)

        let answer = try await service.answer(
            question: "문경계곡 기온 알려줘",
            snapshots: [first, named],
            selectedSnapshot: nil,
            previousIntents: []
        )

        XCTAssertEqual(answer.valleyID, named.valley.id)
        XCTAssertEqual(answer.snapshotID, named.snapshotID)
        let request = try XCTUnwrap(capturedRequest)
        let input = try XCTUnwrap(try requestJSON(from: request)["input"] as? String)
        let inputJSON = try inputJSON(from: input)
        let riskSnapshot = try XCTUnwrap(
            inputJSON["selected_risk_snapshot"] as? [String: Any]
        )
        let valley = try XCTUnwrap(riskSnapshot["valley"] as? [String: Any])
        let weather = try XCTUnwrap(
            riskSnapshot["weather_observation"] as? [String: Any]
        )
        XCTAssertEqual(valley["name"] as? String, "문경계곡")
        XCTAssertEqual(weather["temperature_celsius"] as? Double, 27)
        XCTAssertNotEqual(riskSnapshot["snapshot_id"] as? String, first.snapshotID)
    }

    func testUnselectedQuestionWithoutValleyAsksForValleyWithoutCallingAnswerModel() async throws {
        let snapshot = makeSnapshot()
        var requestCount = 0
        let chatService = GeminiChatService(apiKey: "test-key") { _ in
            requestCount += 1
            return try self.response(output: "호출되면 안 됩니다.")
        }
        let matcher = try matcher(output: """
        {"scope":"in_domain","matched_valley_id":null,"intents":["temperature"],"confidence":"low","needs_clarification":true,"clarification_reason":"계곡을 확정할 수 없음"}
        """)
        let service = RiskChatAnswerService(chatService: chatService, matcher: matcher)

        let answer = try await service.answer(
            question: "오늘 날씨 알려줘",
            snapshots: [snapshot],
            selectedSnapshot: nil,
            previousIntents: []
        )

        XCTAssertEqual(requestCount, 0)
        XCTAssertEqual(answer.matchSource, .local)
        XCTAssertTrue(answer.needsClarification)
        XCTAssertTrue(answer.text.contains("계곡을 선택"))
    }

    func testSelectedContextRejectsAnotherValleyWithoutSendingWrongMetadata() async throws {
        let selected = makeSnapshot()
        let other = makeSnapshot(
            snapshotID: "snapshot-2",
            valleyID: "valley-2",
            valleyName: "문경계곡",
            temperature: 27
        )
        var requestCount = 0
        let chatService = GeminiChatService(apiKey: "test-key") { _ in
            requestCount += 1
            return try self.response(output: "호출되면 안 됩니다.")
        }
        let matcher = try matcher(output: """
        {"scope":"in_domain","matched_valley_id":"valley-2","intents":["temperature"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
        """)
        let service = RiskChatAnswerService(chatService: chatService, matcher: matcher)

        let answer = try await service.answer(
            question: "문경계곡 기온 알려줘",
            snapshots: [selected, other],
            selectedSnapshot: selected,
            previousIntents: []
        )

        XCTAssertEqual(requestCount, 0)
        XCTAssertEqual(answer.valleyID, selected.valley.id)
        XCTAssertEqual(answer.matchSource, .local)
        XCTAssertTrue(answer.needsClarification)
        XCTAssertTrue(answer.text.contains("문경계곡 정보를 보려면"))
    }

    func testSelectedContextUnknownValleyReferenceStillAsksToReselect() async throws {
        let selected = makeSnapshot()
        var answerRequestCount = 0
        let chatService = GeminiChatService(apiKey: "test-key") { _ in
            answerRequestCount += 1
            return try self.response(output: "호출되면 안 됩니다.")
        }
        let matcher = try matcher(output: """
        {"scope":"in_domain","matched_valley_id":null,"intents":["temperature"],"confidence":"low","needs_clarification":true,"clarification_reason":"선택 계곡이 아닌 별도 계곡 이름"}
        """)
        let service = RiskChatAnswerService(chatService: chatService, matcher: matcher)

        let answer = try await service.answer(
            question: "후보에 없는 다른 계곡 기온 알려줘",
            snapshots: [selected],
            selectedSnapshot: selected,
            previousIntents: []
        )

        XCTAssertEqual(answerRequestCount, 0)
        XCTAssertEqual(answer.valleyID, selected.valley.id)
        XCTAssertTrue(answer.needsClarification)
        XCTAssertTrue(answer.text.contains("현재 대화는 고선계곡을 기준"))
        XCTAssertTrue(answer.text.contains("다른 계곡 정보를 보려면 계곡을 다시 선택"))
    }

    func testNoSnapshotsThrowsBeforeCallingGemini() async throws {
        var requestCount = 0
        let chatService = GeminiChatService(apiKey: "test-key") { _ in
            requestCount += 1
            return try self.response(output: "호출되면 안 됩니다.")
        }
        let matcher = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in
            requestCount += 1
            return try self.response(output: "호출되면 안 됩니다.")
        }
        let service = RiskChatAnswerService(chatService: chatService, matcher: matcher)

        do {
            _ = try await service.answer(
                question: "기온 알려줘",
                snapshots: [],
                selectedSnapshot: nil,
                previousIntents: []
            )
            XCTFail("Expected noSnapshots")
        } catch let error as RiskChatAnswerError {
            guard case .noSnapshots = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
        XCTAssertEqual(requestCount, 0)
    }
}

private extension RiskChatAnswerServiceTests {
    func matcher(output: String) throws -> GeminiRiskQuestionMatchingService {
        let response = try response(output: output)
        return GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in response }
    }

    func requestJSON(from request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(
            JSONSerialization.jsonObject(with: body) as? [String: Any]
        )
    }

    func inputJSON(from input: String) throws -> [String: Any] {
        try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(input.utf8)) as? [String: Any]
        )
    }

    func response(output: String) throws -> GeminiInteractionResponseDTO {
        let escapedOutput = try JSONEncoder().encode(output)
        let escaped = try XCTUnwrap(String(data: escapedOutput, encoding: .utf8))
        let json = """
        {
          "status": "completed",
          "steps": [{
            "type": "model_output",
            "content": [{"type": "text", "text": \(escaped)}]
          }]
        }
        """
        return try JSONDecoder().decode(
            GeminiInteractionResponseDTO.self,
            from: Data(json.utf8)
        )
    }

    func makeSnapshot(
        snapshotID: String = "snapshot-1",
        valleyID: String = "valley-1",
        valleyName: String = "고선계곡",
        temperature: Double = 22
    ) -> RiskSnapshot {
        RiskSnapshot(
            snapshotID: snapshotID,
            generatedAt: "2026-08-22T09:30:00+09:00",
            valley: .init(
                id: valleyID,
                name: valleyName,
                latitude: 36.1,
                longitude: 128.1
            ),
            weatherObservation: .init(
                availability: .available,
                source: "기상청",
                observedAt: "2026-08-22T09:10:00+09:00",
                precipitationType: "비",
                oneHourRainfallMillimeters: 3.5,
                temperatureCelsius: temperature,
                windSpeedMetersPerSecond: 4
            ),
            water: .init(
                stationObservation: .init(
                    availability: .available,
                    source: "홍수통제소",
                    stationCode: "station-1",
                    stationName: "고선관측소",
                    observedAt: "2026-08-22T09:00:00+09:00",
                    waterLevelMeters: 1.8
                ),
                valleyEstimate: .init(
                    availability: .available,
                    calculatedAt: "2026-08-22T09:15:00+09:00",
                    referenceObservationAt: "2026-08-22T09:00:00+09:00",
                    waterLevelMeters: 2.1,
                    methodVersion: "v1"
                ),
                actualDepth: .init(
                    availability: .available,
                    source: "현장",
                    measuredAt: "2026-08-22T09:00:00+09:00",
                    depthMeters: 0.85
                ),
                actualDepthRange: .init(
                    availability: .available,
                    source: "현장 집계",
                    periodStartedAt: "2026-08-01T00:00:00+09:00",
                    periodEndedAt: "2026-08-22T09:00:00+09:00",
                    minimumDepthMeters: 0.4,
                    maximumDepthMeters: 1.2
                ),
                predictions: .init(
                    availability: .available,
                    calculatedAt: "2026-08-22T09:30:00+09:00",
                    methodVersion: "v1",
                    values: [
                        .init(
                            forecastAt: "2026-08-22T10:00:00+09:00",
                            waterLevelMeters: 2.2
                        )
                    ]
                )
            ),
            riskAssessment: .init(
                availability: .available,
                assessedAt: "2026-08-22T09:20:00+09:00",
                grade: "주의",
                reasons: ["강수량 증가"],
                recommendedActions: ["물가에서 이탈하세요."]
            )
        )
    }
}
