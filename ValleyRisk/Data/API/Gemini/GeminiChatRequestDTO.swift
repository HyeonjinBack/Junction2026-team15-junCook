//
//  GeminiChatRequestDTO.swift
//  ValleyRisk
//

import Foundation

/// Gemini Interactions API에 시스템 프롬프트와 입력 원문을 전달하는 요청입니다.
nonisolated struct GeminiChatRequestDTO: Encodable, Sendable {
    let model: String
    let systemInstruction: String
    let input: String
    let generationConfig: GenerationConfig
    let store: Bool

    init(
        input: String,
        systemInstruction: String = GeminiChatPrompt.systemInstruction
    ) {
        model = GeminiEndpoint.model
        self.systemInstruction = systemInstruction
        self.input = input
        generationConfig = GenerationConfig(
            thinkingLevel: "low",
            maxOutputTokens: 1_024,
            temperature: 0.2
        )
        store = false
    }

    enum CodingKeys: String, CodingKey {
        case model
        case systemInstruction = "system_instruction"
        case input
        case generationConfig = "generation_config"
        case store
    }

    struct GenerationConfig: Encodable, Sendable {
        let thinkingLevel: String
        let maxOutputTokens: Int
        let temperature: Double

        enum CodingKeys: String, CodingKey {
            case thinkingLevel = "thinking_level"
            case maxOutputTokens = "max_output_tokens"
            case temperature
        }
    }
}
