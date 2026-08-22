//
//  GeminiRiskQuestionMatchDTO.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// Gemini가 사용자 질문 속 계곡 이름을 후보와 연결할 때 사용하는 최소 식별 정보입니다.
nonisolated struct GeminiRiskValleyCandidateDTO: Codable, Equatable, Sendable {
    let id: String
    let name: String
}

/// 사용자 질문을 계곡 후보에 연결하기 위한 라우팅 전용 입력입니다.
/// 기상·수문 값은 포함하지 않습니다.
nonisolated struct GeminiRiskQuestionMatchInputDTO: Codable, Equatable, Sendable {
    let userQuestion: String
    let selectedValley: GeminiRiskValleyCandidateDTO?
    let valleyCandidates: [GeminiRiskValleyCandidateDTO]
    let previousIntents: [RiskQuestionIntent]

    enum CodingKeys: String, CodingKey {
        case userQuestion = "user_question"
        case selectedValley = "selected_valley"
        case valleyCandidates = "valley_candidates"
        case previousIntents = "previous_intents"
    }
}

/// 계곡 이름 라우팅 API의 구조화 응답입니다.
nonisolated struct GeminiRiskQuestionMatchDTO: Decodable, Equatable, Sendable {
    enum Scope: String, Codable, CaseIterable, Sendable {
        case inDomain = "in_domain"
        case outOfScope = "out_of_scope"
    }

    let scope: Scope?
    let matchedValleyID: String?
    let intents: [RiskQuestionIntent]
    let confidence: Confidence
    let needsClarification: Bool
    let clarificationReason: String?

    enum Confidence: String, Codable, CaseIterable, Sendable {
        case high
        case medium
        case low
    }

    enum CodingKeys: String, CodingKey {
        case scope
        case matchedValleyID = "matched_valley_id"
        case intents
        case confidence
        case needsClarification = "needs_clarification"
        case clarificationReason = "clarification_reason"
    }

    var domainMatch: RiskQuestionMatch? {
        guard scope == .inDomain, let matchedValleyID, !needsClarification else {
            return nil
        }

        let mappedConfidence: Double
        switch confidence {
        case .high: mappedConfidence = 1.0
        case .medium: mappedConfidence = 0.6
        case .low: mappedConfidence = 0.2
        }

        return RiskQuestionMatch(
            valleyID: matchedValleyID,
            intents: intents,
            confidence: mappedConfidence
        )
    }
}

/// Interactions API에 보내는 계곡 라우팅 요청입니다.
nonisolated struct GeminiRiskQuestionMatchRequestDTO: Encodable, Sendable {
    let model: String
    let systemInstruction: String
    let input: String
    let generationConfig: GenerationConfig
    let responseFormat: ResponseFormat
    let store: Bool

    init(
        input: String,
        systemInstruction: String = GeminiRiskQuestionPrompt.routingInstruction
    ) {
        model = GeminiEndpoint.model
        self.systemInstruction = systemInstruction
        self.input = input
        generationConfig = GenerationConfig(thinkingLevel: "low", maxOutputTokens: 192)
        responseFormat = .riskQuestionMatch
        store = false
    }

    enum CodingKeys: String, CodingKey {
        case model
        case systemInstruction = "system_instruction"
        case input
        case generationConfig = "generation_config"
        case responseFormat = "response_format"
        case store
    }

    struct GenerationConfig: Encodable, Sendable {
        let thinkingLevel: String
        let maxOutputTokens: Int

        enum CodingKeys: String, CodingKey {
            case thinkingLevel = "thinking_level"
            case maxOutputTokens = "max_output_tokens"
        }
    }

    struct ResponseFormat: Encodable, Sendable {
        let type: String
        let mimeType: String
        let schema: Schema

        enum CodingKeys: String, CodingKey {
            case type
            case mimeType = "mime_type"
            case schema
        }

        static let riskQuestionMatch = ResponseFormat(
            type: "text",
            mimeType: "application/json",
            schema: Schema(
                type: "object",
                properties: [
                    "scope": Property(
                        type: .string,
                        enumValues: GeminiRiskQuestionMatchDTO.Scope.allCases.map(\.rawValue)
                    ),
                    "matched_valley_id": Property(type: .stringOrNull),
                    "intents": Property(
                        type: .array,
                        items: Property(
                            type: .string,
                            enumValues: RiskQuestionIntent.allCases.map(\.rawValue)
                        )
                    ),
                    "confidence": Property(
                        type: .string,
                        enumValues: GeminiRiskQuestionMatchDTO.Confidence.allCases.map(\.rawValue)
                    ),
                    "needs_clarification": Property(type: .boolean),
                    "clarification_reason": Property(type: .stringOrNull)
                ],
                required: [
                    "scope",
                    "matched_valley_id",
                    "intents",
                    "confidence",
                    "needs_clarification",
                    "clarification_reason"
                ],
                additionalProperties: false
            )
        )
    }

    struct Schema: Encodable, Sendable {
        let type: String
        let properties: [String: Property]
        let required: [String]
        let additionalProperties: Bool

        enum CodingKeys: String, CodingKey {
            case type
            case properties
            case required
            case additionalProperties
        }
    }

    struct Property: Encodable, Sendable {
        let type: JSONType
        let items: PropertyBox?
        let enumValues: [String]?

        init(
            type: JSONType,
            items: Property? = nil,
            enumValues: [String]? = nil
        ) {
            self.type = type
            self.items = items.map(PropertyBox.init)
            self.enumValues = enumValues
        }

        enum CodingKeys: String, CodingKey {
            case type
            case items
            case enumValues = "enum"
        }
    }

    final class PropertyBox: Encodable, @unchecked Sendable {
        let property: Property

        init(_ property: Property) {
            self.property = property
        }

        func encode(to encoder: Encoder) throws {
            try property.encode(to: encoder)
        }
    }

    enum JSONType: Encodable, Sendable {
        case string
        case stringOrNull
        case boolean
        case array

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .string:
                try container.encode("string")
            case .stringOrNull:
                try container.encode(["string", "null"])
            case .boolean:
                try container.encode("boolean")
            case .array:
                try container.encode("array")
            }
        }
    }
}
