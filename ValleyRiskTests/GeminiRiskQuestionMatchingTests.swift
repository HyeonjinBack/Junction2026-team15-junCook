//
//  GeminiRiskQuestionMatchingTests.swift
//  ValleyRiskTests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest
@testable import ValleyRisk

@MainActor
final class GeminiRiskQuestionMatchingTests: XCTestCase {
    func testRequestContainsOnlyQuestionValleysAndPreviousIntents() throws {
        let input = try GeminiRiskQuestionPrompt.makeInput(
            question: "테스트 계곡의 수심이 궁금해요",
            selectedValley: GeminiRiskValleyCandidateDTO(id: "v-1", name: "테스트 계곡"),
            candidates: [
                GeminiRiskValleyCandidateDTO(id: "v-1", name: "테스트 계곡"),
                GeminiRiskValleyCandidateDTO(id: "v-2", name: "다른 계곡")
            ],
            previousIntents: [.actualDepth]
        )

        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(input.utf8)) as? [String: Any]
        )
        XCTAssertEqual(json.keys.sorted(), [
            "previous_intents", "selected_valley", "user_question", "valley_candidates"
        ])
        XCTAssertNil(json["risk_snapshot"])
        XCTAssertNil(json["water"])
        XCTAssertNil(json["weather"])
        XCTAssertEqual(json["user_question"] as? String, "테스트 계곡의 수심이 궁금해요")
    }

    func testEndpointUsesQuestionMatcherContract() throws {
        let requestBody = GeminiRiskQuestionMatchRequestDTO(input: "{}")
        let endpoint = try GeminiEndpoint.interaction(body: requestBody, apiKey: "test-key")
        let request = try endpoint.makeURLrequest()
        let body = try XCTUnwrap(request.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])

        XCTAssertEqual(json["model"] as? String, "gemini-3.6-flash")
        XCTAssertEqual(json["store"] as? Bool, false)
        let config = try XCTUnwrap(json["generation_config"] as? [String: Any])
        XCTAssertEqual(config["thinking_level"] as? String, "low")
        XCTAssertEqual(config["max_output_tokens"] as? Int, 192)
        let format = try XCTUnwrap(json["response_format"] as? [String: Any])
        XCTAssertEqual(format["type"] as? String, "text")
        XCTAssertEqual(format["mime_type"] as? String, "application/json")
        let schema = try XCTUnwrap(format["schema"] as? [String: Any])
        let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
        let intents = try XCTUnwrap(properties["intents"] as? [String: Any])
        XCTAssertEqual(intents["type"] as? String, "array")
        let intentItems = try XCTUnwrap(intents["items"] as? [String: Any])
        let intentValues = try XCTUnwrap(intentItems["enum"] as? [String])
        XCTAssertTrue(intentValues.contains("visitorSuitability"))
        XCTAssertTrue(
            (json["system_instruction"] as? String)?.contains("수위") == true
        )
        XCTAssertTrue(
            (json["system_instruction"] as? String)?.contains("계곡 방문") == true
        )
    }

    func testServiceValidatesAndReturnsQuestionMatch() async throws {
        let response = try decodeResponse(output: """
        {"scope":"in_domain","matched_valley_id":"v-1","intents":["actualDepth"],"confidence":"high","needs_clarification":false,"clarification_reason":null}
        """)
        var capturedRequest: URLRequest?
        let service = GeminiRiskQuestionMatchingService(apiKey: "test-key") { request in
            capturedRequest = request
            return response
        }

        let result = try await service.match(
            question: "테스트 계곡 수심",
            selectedValley: GeminiRiskValleyCandidateDTO(id: "v-1", name: "테스트 계곡"),
            candidates: [GeminiRiskValleyCandidateDTO(id: "v-1", name: "테스트 계곡")],
            previousIntents: []
        )

        XCTAssertEqual(result.matchedValleyID, "v-1")
        XCTAssertEqual(result.intents, [.actualDepth])
        XCTAssertEqual(result.confidence, .high)
        XCTAssertFalse(result.needsClarification)
        XCTAssertNotNil(capturedRequest)
    }

    func testServiceRejectsValleyOutsideCandidates() async throws {
        let response = try decodeResponse(output: """
        {"scope":"in_domain","matched_valley_id":"not-allowed","intents":[],"confidence":"low","needs_clarification":false,"clarification_reason":null}
        """)
        let service = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in response }

        do {
            _ = try await service.match(
                question: "어디야?",
                candidates: [GeminiRiskValleyCandidateDTO(id: "v-1", name: "테스트 계곡")]
            )
            XCTFail("Expected unmatchedValley")
        } catch let error as GeminiRiskQuestionMatchingError {
            guard case .unmatchedValley("not-allowed") = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }

    func testClarificationRequiresReason() async throws {
        let response = try decodeResponse(output: """
        {"scope":"in_domain","matched_valley_id":null,"intents":[],"confidence":"low","needs_clarification":true,"clarification_reason":null}
        """)
        let service = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in response }

        do {
            _ = try await service.match(
                question: "알려줘",
                candidates: [GeminiRiskValleyCandidateDTO(id: "v-1", name: "테스트 계곡")]
            )
            XCTFail("Expected clarificationRequired")
        } catch let error as GeminiRiskQuestionMatchingError {
            guard case .clarificationRequired = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }

    func testMediumConfidenceRequiresClarification() async throws {
        let response = try decodeResponse(output: """
        {"scope":"in_domain","matched_valley_id":"v-1","intents":["actualDepth"],"confidence":"medium","needs_clarification":false,"clarification_reason":null}
        """)
        let service = GeminiRiskQuestionMatchingService(apiKey: "test-key") { _ in response }

        do {
            _ = try await service.match(
                question: "물이 어느 정도야?",
                candidates: [GeminiRiskValleyCandidateDTO(id: "v-1", name: "테스트 계곡")]
            )
            XCTFail("Expected clarificationRequired")
        } catch let error as GeminiRiskQuestionMatchingError {
            guard case .clarificationRequired = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }
}

private extension GeminiRiskQuestionMatchingTests {
    func decodeResponse(output: String) throws -> GeminiInteractionResponseDTO {
        let outputData = try JSONEncoder().encode(output)
        let encodedOutput = try XCTUnwrap(String(data: outputData, encoding: .utf8))
        let json = """
        {
          "status": "completed",
          "steps": [{
            "type": "model_output",
            "content": [{"type": "text", "text": \(encodedOutput)}]
          }]
        }
        """
        return try JSONDecoder().decode(
            GeminiInteractionResponseDTO.self,
            from: Data(json.utf8)
        )
    }
}
