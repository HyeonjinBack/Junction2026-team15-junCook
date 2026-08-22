//
//  GeminiChatService.swift
//  ValleyRisk
//

import Foundation

nonisolated enum GeminiChatError: Error, Sendable {
    case emptyQuestion
    case missingValleyDetail
    case interactionNotCompleted
    case missingOutput
}

extension GeminiChatError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .emptyQuestion:
            return "질문을 입력해 주세요."
        case .missingValleyDetail:
            return "선택한 계곡의 상세 정보를 아직 불러오지 못했어요."
        case .interactionNotCompleted, .missingOutput:
            return "답변을 불러오지 못했어요. 잠시 후 다시 시도해 주세요."
        }
    }
}

/// 선택한 계곡의 대시보드 출력 원문을 가공하지 않고 Gemini에 전달합니다.
@MainActor
final class GeminiChatService {
    private let networkClient: NetworkClient
    private let apiKey: String?

    init(
        networkClient: NetworkClient? = nil,
        apiKey: String? = AppConfiguration.geminiAPIKey
    ) {
        self.networkClient = networkClient ?? NetworkClient()
        self.apiKey = apiKey
    }

    func answer(question: String, valleyDetailText: String) async throws -> String {
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GeminiChatError.emptyQuestion
        }
        guard !valleyDetailText.isEmpty else {
            throw GeminiChatError.missingValleyDetail
        }

        let input = GeminiChatPrompt.makeInput(
            question: question,
            valleyDetailText: valleyDetailText
        )
        let body = GeminiChatRequestDTO(input: input)
        let endpoint = try GeminiEndpoint.interaction(body: body, apiKey: apiKey)
        let request = try endpoint.makeURLrequest()
        let response: GeminiInteractionResponseDTO = try await networkClient.request(for: request)

        guard response.status == "completed" else {
            throw GeminiChatError.interactionNotCompleted
        }
        guard let output = response.outputText else {
            throw GeminiChatError.missingOutput
        }

        return output
    }
}
