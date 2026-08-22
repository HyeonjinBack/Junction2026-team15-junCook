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
    func testLocalCompositeMatchUsesNoGeminiTokens() async throws {
        let snapshot = makeSnapshot()
        var geminiRequestCount = 0
        let matcher = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in
            geminiRequestCount += 1
            return try self.response(
                output: """
                {"matched_valley_id":"valley-1","intents":["temperature"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
                """
            )
        }
        let service = RiskChatAnswerService(matcher: matcher)

        let answer = try await service.answer(
            question: "고선계곡의 수심하고 기온 알려줘",
            snapshots: [snapshot],
            selectedSnapshot: snapshot,
            previousIntents: []
        )

        XCTAssertEqual(geminiRequestCount, 0)
        XCTAssertEqual(answer.matchSource, .local)
        XCTAssertEqual(Set(answer.intents), Set([.actualDepth, .temperature]))
        XCTAssertTrue(answer.text.contains("실제 수심은 0.85m"))
        XCTAssertTrue(answer.text.contains("기온 22℃"))
    }

    func testTypoFallbackUsesGeminiOnlyForIntentMatching() async throws {
        let snapshot = makeSnapshot()
        var capturedRequest: URLRequest?
        let matcher = GeminiRiskQuestionMatchingService(apiKey: "test-key") { request in
            capturedRequest = request
            return try self.response(
                output: """
                {"matched_valley_id":"valley-1","intents":["temperature"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
                """
            )
        }
        let service = RiskChatAnswerService(matcher: matcher)

        let answer = try await service.answer(
            question: "기옹 알려줘",
            snapshots: [snapshot],
            selectedSnapshot: snapshot,
            previousIntents: []
        )

        XCTAssertEqual(answer.matchSource, .gemini)
        XCTAssertEqual(answer.intents, [.temperature])
        XCTAssertEqual(answer.text, "고선계곡의 기온 22℃입니다. 관측 기준 시각은 2026-08-22T09:10:00+09:00이며, 출처는 기상청입니다.")

        let body = try XCTUnwrap(capturedRequest?.httpBody)
        let requestJSON = try XCTUnwrap(
            JSONSerialization.jsonObject(with: body) as? [String: Any]
        )
        let input = try XCTUnwrap(requestJSON["input"] as? String)
        XCTAssertFalse(input.contains("0.85"), "Gemini에 실제 수심 값을 보내면 안 됩니다.")
        XCTAssertFalse(input.contains("22"), "Gemini에 기온 값을 보내면 안 됩니다.")
        XCTAssertFalse(input.contains("risk_snapshot"))

        let matchingInput = try JSONDecoder().decode(
            GeminiRiskQuestionMatchInputDTO.self,
            from: Data(input.utf8)
        )
        XCTAssertEqual(matchingInput.selectedValley?.id, snapshot.valley.id)
        XCTAssertEqual(matchingInput.valleyCandidates, [
            GeminiRiskValleyCandidateDTO(id: snapshot.valley.id, name: snapshot.valley.name)
        ], "선택 계곡이 확정되면 Gemini 후보를 한 개로 제한해야 합니다.")
    }

    func testGeminiClarificationNeverBecomesSafetyAnswer() async throws {
        let snapshot = makeSnapshot()
        let matcher = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in
            try self.response(
                output: """
                {"matched_valley_id":null,"intents":[],"confidence":"low","needs_clarification":true,"clarification_reason":"모호한 질문"}
                """
            )
        }
        let service = RiskChatAnswerService(matcher: matcher)

        let answer = try await service.answer(
            question: "그거 어때?",
            snapshots: [snapshot],
            selectedSnapshot: snapshot,
            previousIntents: []
        )

        XCTAssertTrue(answer.needsClarification)
        XCTAssertEqual(answer.matchSource, .gemini)
        XCTAssertFalse(answer.text.contains("모호한 질문"), "Gemini가 만든 문장을 그대로 표시하면 안 됩니다.")
        XCTAssertTrue(answer.text.contains("실제 수심, 관측소 수위, 계곡 추정 수위, 예측 수위"))
    }

    func testPartiallyRecognizedCompositeTyposUseGeminiWithoutDroppingIntent() async throws {
        let snapshot = makeSnapshot()
        var requestCount = 0
        let matcher = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in
            requestCount += 1
            return try self.response(
                output: """
                {"matched_valley_id":"valley-1","intents":["temperature"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
                """
            )
        }
        let service = RiskChatAnswerService(matcher: matcher)

        for question in ["수심이랑 기옹 알려줘", "수심, 기옹", "수심 기옹", "수심도 기옹도"] {
            let answer = try await service.answer(
                question: question,
                snapshots: [snapshot],
                selectedSnapshot: snapshot,
                previousIntents: []
            )

            XCTAssertEqual(answer.matchSource, .gemini)
            XCTAssertEqual(Set(answer.intents), Set([.actualDepth, .temperature]))
            XCTAssertTrue(answer.text.contains("실제 수심은 0.85m"))
            XCTAssertTrue(answer.text.contains("기온 22℃"))
        }
        XCTAssertEqual(requestCount, 4)
    }

    func testBareWaterLevelIsClarifiedLocallyWithoutGeminiCall() async throws {
        let snapshot = makeSnapshot()
        var requestCount = 0
        let matcher = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in
            requestCount += 1
            return try self.response(
                output: """
                {"matched_valley_id":"valley-1","intents":["stationWaterLevel"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
                """
            )
        }
        let service = RiskChatAnswerService(matcher: matcher)

        let answer = try await service.answer(
            question: "수위 알려줘",
            snapshots: [snapshot],
            selectedSnapshot: snapshot,
            previousIntents: []
        )

        XCTAssertEqual(requestCount, 0)
        XCTAssertEqual(answer.matchSource, .local)
        XCTAssertTrue(answer.needsClarification)
        XCTAssertTrue(answer.text.contains("관측소 수위"))
        XCTAssertTrue(answer.text.contains("계곡 추정 수위"))
        XCTAssertTrue(answer.text.contains("예측 수위"))
        XCTAssertFalse(answer.text.contains("1.8m"))
    }

    func testUnresolvedOtherValleyTypoSendsAllCandidatesToGemini() async throws {
        let selected = makeSnapshot()
        let other = makeSnapshot(
            snapshotID: "snapshot-2",
            valleyID: "valley-2",
            valleyName: "문경계곡"
        )
        var capturedRequest: URLRequest?
        let matcher = GeminiRiskQuestionMatchingService(apiKey: "test-key") { request in
            capturedRequest = request
            return try self.response(
                output: """
                {"matched_valley_id":"valley-2","intents":["temperature"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
                """
            )
        }
        let service = RiskChatAnswerService(matcher: matcher)

        let answer = try await service.answer(
            question: "뭉개계곡의 기온 알려줘",
            snapshots: [selected, other],
            selectedSnapshot: selected,
            previousIntents: []
        )

        XCTAssertEqual(answer.valleyID, other.valley.id)
        XCTAssertTrue(answer.text.contains("문경계곡의 기온"))

        let body = try XCTUnwrap(capturedRequest?.httpBody)
        let requestJSON = try XCTUnwrap(
            JSONSerialization.jsonObject(with: body) as? [String: Any]
        )
        let input = try XCTUnwrap(requestJSON["input"] as? String)
        let matchingInput = try JSONDecoder().decode(
            GeminiRiskQuestionMatchInputDTO.self,
            from: Data(input.utf8)
        )
        XCTAssertEqual(Set(matchingInput.valleyCandidates.map(\.id)), Set(["valley-1", "valley-2"]))
    }
}

private extension RiskChatAnswerServiceTests {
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
        valleyName: String = "고선계곡"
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
                temperatureCelsius: 22,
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
                predictions: .init(
                    availability: .available,
                    calculatedAt: "2026-08-22T09:30:00+09:00",
                    methodVersion: "v1",
                    values: []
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
