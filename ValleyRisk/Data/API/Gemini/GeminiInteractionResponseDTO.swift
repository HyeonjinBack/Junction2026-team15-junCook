//
//  GeminiInteractionResponseDTO.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// Gemini Interactions API의 공통 응답 중 질문 매칭에 필요한 항목만 파싱합니다.
nonisolated struct GeminiInteractionResponseDTO: Decodable, Sendable {
    let id: String?
    let status: String?
    let steps: [Step]?
    let errors: [InteractionError]?

    struct Step: Decodable, Sendable {
        let type: String
        let content: [Content]?
    }

    struct Content: Decodable, Sendable {
        let type: String
        let text: String?
    }

    struct InteractionError: Decodable, Sendable {
        let code: String?
        let message: String?
    }

    var outputText: String? {
        guard let modelOutput = steps?.last(where: { $0.type == "model_output" }) else {
            return nil
        }

        let output = (modelOutput.content ?? [])
            .filter { $0.type == "text" }
            .compactMap(\.text)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return output.isEmpty ? nil : output
    }
}
