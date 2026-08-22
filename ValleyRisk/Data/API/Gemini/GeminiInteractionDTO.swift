//
//  GeminiInteractionDTO.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated struct GeminiInteractionRequestDTO: Encodable {
    let model: String
    let systemInstruction: String
    let input: String
    let generationConfig: GenerationConfig
    let responseFormat: ResponseFormat
    let store: Bool
    let stream: Bool

    init(input: String, stream: Bool = false) {
        model = GeminiEndpoint.model
        systemInstruction = GeminiRiskPrompt.systemInstruction
        self.input = input
        generationConfig = GenerationConfig(
            thinkingLevel: "low",
            maxOutputTokens: 512
        )
        responseFormat = .riskAnswer
        store = false
        self.stream = stream
    }

    enum CodingKeys: String, CodingKey {
        case model
        case systemInstruction = "system_instruction"
        case input
        case generationConfig = "generation_config"
        case responseFormat = "response_format"
        case store
        case stream
    }

    struct GenerationConfig: Encodable {
        let thinkingLevel: String
        let maxOutputTokens: Int

        enum CodingKeys: String, CodingKey {
            case thinkingLevel = "thinking_level"
            case maxOutputTokens = "max_output_tokens"
        }
    }

    struct ResponseFormat: Encodable {
        let type: String
        let mimeType: String
        let schema: ResponseSchema

        enum CodingKeys: String, CodingKey {
            case type
            case mimeType = "mime_type"
            case schema
        }

        static let riskAnswer = ResponseFormat(
            type: "text",
            mimeType: "application/json",
            schema: ResponseSchema(
                type: "object",
                properties: [
                    "snapshot_id": Property(type: "string"),
                    "answer_ko": Property(type: "string"),
                    "used_fact_sections": Property(
                        type: "array",
                        items: Property(type: "string", allowedValues: GeminiFactSection.allCases.map(\.rawValue))
                    ),
                    "insufficient_data": Property(type: "boolean")
                ],
                required: [
                    "snapshot_id",
                    "answer_ko",
                    "used_fact_sections",
                    "insufficient_data"
                ],
                additionalProperties: false
            )
        )
    }

    struct ResponseSchema: Encodable {
        let type: String
        let properties: [String: Property]
        let required: [String]
        let additionalProperties: Bool
    }

    struct Property: Encodable {
        let type: String
        let items: PropertyBox?
        let allowedValues: [String]?

        init(
            type: String,
            items: Property? = nil,
            allowedValues: [String]? = nil
        ) {
            self.type = type
            self.items = items.map(PropertyBox.init)
            self.allowedValues = allowedValues
        }

        enum CodingKeys: String, CodingKey {
            case type
            case items
            case allowedValues = "enum"
        }
    }

    /// 재귀적인 JSON Schema 항목을 값 타입으로 인코딩하기 위한 래퍼입니다.
    final class PropertyBox: Encodable {
        let property: Property

        init(_ property: Property) {
            self.property = property
        }

        func encode(to encoder: Encoder) throws {
            try property.encode(to: encoder)
        }
    }
}

nonisolated struct GeminiInteractionResponseDTO: Decodable {
    let id: String?
    let status: String?
    let steps: [Step]?
    let errors: [InteractionError]?

    struct Step: Decodable {
        let type: String
        let content: [Content]?
    }

    struct Content: Decodable {
        let type: String
        let text: String?
    }

    struct InteractionError: Decodable {
        let code: String?
        let message: String?
    }

    var outputText: String? {
        guard let modelOutput = steps?.last(where: { $0.type == "model_output" }) else {
            return nil
        }

        let parts = (modelOutput.content ?? [])
            .filter { $0.type == "text" }
            .compactMap(\.text)

        let output = parts.joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return output.isEmpty ? nil : output
    }
}

nonisolated enum GeminiFactSection: String, Codable, CaseIterable, Sendable {
    case valley
    case weatherObservation = "weather_observation"
    case stationWaterLevel = "station_water_level"
    case valleyEstimatedWaterLevel = "valley_estimated_water_level"
    case actualWaterDepth = "actual_water_depth"
    case actualWaterDepthRange = "actual_water_depth_range"
    case waterLevelPredictions = "water_level_predictions"
    case riskAssessment = "risk_assessment"
}

nonisolated struct GeminiRiskAnswerDTO: Decodable, Equatable, Sendable {
    let snapshotID: String
    let answerKo: String
    let usedFactSections: [GeminiFactSection]
    let insufficientData: Bool

    enum CodingKeys: String, CodingKey {
        case snapshotID = "snapshot_id"
        case answerKo = "answer_ko"
        case usedFactSections = "used_fact_sections"
        case insufficientData = "insufficient_data"
    }
}

nonisolated struct GeminiRiskReply: Equatable, Sendable {
    let interactionID: String?
    let answer: GeminiRiskAnswerDTO
}
