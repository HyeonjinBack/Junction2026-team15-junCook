//
//  GeminiChatService.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/23/26.
//

import Foundation

nonisolated enum GeminiChatError: Error, Sendable {
    case emptyQuestion
    case interactionNotCompleted(status: String)
    case missingOutput
}

extension GeminiChatError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .emptyQuestion:
            return "질문을 입력해 주세요."
        case .interactionNotCompleted, .missingOutput:
            return "Gemini 답변을 불러오지 못했습니다. 잠시 후 다시 시도해 주세요."
        }
    }
}

/// 사용자 질문과 선택 계곡의 최신 `RiskSnapshot`을 Gemini에 전달합니다.
final class GeminiChatService {
    typealias RequestHandler = @MainActor (URLRequest) async throws -> GeminiInteractionResponseDTO

    private let requestHandler: RequestHandler?
    private let networkClient: NetworkClient?
    private let apiKey: String?

    init(
        networkClient: NetworkClient = NetworkClient(),
        apiKey: String? = AppConfiguration.geminiAPIKey
    ) {
        self.networkClient = networkClient
        self.apiKey = apiKey
        requestHandler = nil
    }

    init(
        apiKey: String,
        requestHandler: @escaping RequestHandler
    ) {
        self.requestHandler = requestHandler
        self.apiKey = apiKey
        networkClient = nil
    }

    func answer(
        question: String,
        snapshot: RiskSnapshot,
        previousIntents: [RiskQuestionIntent],
        apiKey: String? = nil
    ) async throws -> String {
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GeminiChatError.emptyQuestion
        }

        let input = try GeminiChatPrompt.makeInput(
            question: question,
            snapshot: snapshot,
            previousIntents: previousIntents
        )

#if DEBUG
        print("""

        ===== Gemini 계곡 메타데이터 채팅 프롬프트 =====
        [system_instruction]
        \(GeminiChatPrompt.systemInstruction)

        [input]
        \(input)
        ============================================

        """)
#endif

        let body = GeminiChatRequestDTO(input: input)
        let endpoint = try GeminiEndpoint.interaction(
            body: body,
            apiKey: apiKey ?? self.apiKey
        )
        let request = try endpoint.makeURLrequest()

        let response: GeminiInteractionResponseDTO
        if let requestHandler {
            response = try await requestHandler(request)
        } else if let networkClient {
            response = try await networkClient.request(for: request)
        } else {
            throw GeminiChatError.missingOutput
        }

        guard response.status == "completed" else {
            throw GeminiChatError.interactionNotCompleted(
                status: response.status ?? "unknown"
            )
        }
        guard let output = response.outputText else {
            throw GeminiChatError.missingOutput
        }

        return output
    }
}
