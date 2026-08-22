//
//  GeminiRiskQuestionMatchingService.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated enum GeminiRiskQuestionMatchingError: Error, Sendable {
    case emptyQuestion
    case noCandidates
    case interactionNotCompleted(status: String)
    case missingOutput
    case invalidStructuredOutput
    case unmatchedValley(String)
    case invalidIntent(String)
    case clarificationRequired
}

extension GeminiRiskQuestionMatchingError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .emptyQuestion:
            return "질문을 입력해 주세요."
        case .noCandidates:
            return "선택 가능한 계곡이 없습니다."
        case .interactionNotCompleted, .missingOutput, .invalidStructuredOutput,
                .unmatchedValley, .invalidIntent, .clarificationRequired:
            return "질문을 정확히 분류할 수 없습니다."
        }
    }
}

/// 계곡을 선택하지 않은 자유 질문의 이름·오타만 후보 ID로 라우팅합니다.
/// 기상·수문 메타데이터나 사용자에게 보일 답변은 이 서비스에 전달하지 않습니다.
final class GeminiRiskQuestionMatchingService {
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

    func match(
        question: String,
        selectedValley: GeminiRiskValleyCandidateDTO? = nil,
        candidates: [GeminiRiskValleyCandidateDTO],
        previousIntents: [RiskQuestionIntent] = [],
        apiKey: String? = nil
    ) async throws -> GeminiRiskQuestionMatchDTO {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { throw GeminiRiskQuestionMatchingError.emptyQuestion }
        guard !candidates.isEmpty else { throw GeminiRiskQuestionMatchingError.noCandidates }

        let input = try GeminiRiskQuestionPrompt.makeInput(
            question: question,
            selectedValley: selectedValley,
            candidates: candidates,
            previousIntents: previousIntents
        )

#if DEBUG
        print("""

        ===== Gemini 계곡 라우팅 프롬프트 =====
        [system_instruction]
        \(GeminiRiskQuestionPrompt.routingInstruction)

        [input]
        \(input)
        ==================================

        """)
#endif

        let body = GeminiRiskQuestionMatchRequestDTO(input: input)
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
            throw GeminiRiskQuestionMatchingError.missingOutput
        }

        guard response.status == "completed" else {
            throw GeminiRiskQuestionMatchingError.interactionNotCompleted(
                status: response.status ?? "unknown"
            )
        }
        guard let output = response.outputText else {
            throw GeminiRiskQuestionMatchingError.missingOutput
        }

        let match: GeminiRiskQuestionMatchDTO
        do {
            match = try JSONDecoder().decode(
                GeminiRiskQuestionMatchDTO.self,
                from: Data(output.utf8)
            )
        } catch {
            throw GeminiRiskQuestionMatchingError.invalidStructuredOutput
        }

        if let valleyID = match.matchedValleyID,
           !candidates.contains(where: { $0.id == valleyID }) {
            throw GeminiRiskQuestionMatchingError.unmatchedValley(valleyID)
        }
        let allowedIntents = Set(RiskQuestionIntent.allCases)
        guard match.intents.allSatisfy({ allowedIntents.contains($0) }) else {
            throw GeminiRiskQuestionMatchingError.invalidIntent("unknown")
        }
        guard let scope = match.scope else {
            throw GeminiRiskQuestionMatchingError.invalidStructuredOutput
        }
        if scope == .outOfScope {
            guard match.matchedValleyID == nil,
                  match.intents.isEmpty,
                  !match.needsClarification,
                  match.clarificationReason == nil
            else {
                throw GeminiRiskQuestionMatchingError.invalidStructuredOutput
            }
            return match
        }
        if match.needsClarification && (match.clarificationReason?.isEmpty ?? true) {
            throw GeminiRiskQuestionMatchingError.clarificationRequired
        }
        if !match.needsClarification {
            guard match.matchedValleyID != nil else {
                throw GeminiRiskQuestionMatchingError.invalidStructuredOutput
            }
            guard selectedValley != nil || match.confidence == .high else {
                throw GeminiRiskQuestionMatchingError.clarificationRequired
            }
        }
        return match
    }
}
