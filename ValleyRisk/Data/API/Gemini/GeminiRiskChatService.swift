//
//  GeminiRiskChatService.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated enum GeminiRiskChatError: Error, Sendable {
    case emptyQuestion
    case interactionNotCompleted(status: String, message: String?)
    case missingOutput
    case invalidStructuredOutput(output: String)
    case snapshotMismatch(expected: String, received: String)
}

extension GeminiRiskChatError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .emptyQuestion:
            return "질문을 입력해 주세요."
        case .interactionNotCompleted:
            return "Gemini가 답변 생성을 완료하지 못했습니다."
        case .missingOutput, .invalidStructuredOutput, .snapshotMismatch:
            return "안전 정보를 검증할 수 없어 답변을 표시하지 않습니다."
        }
    }
}

/// 계산이 완료된 `RiskSnapshot`을 Gemini가 한국어로 설명하도록 요청합니다.
///
/// `store`를 끈 stateless 요청이며, 후속 대화가 필요할 때는 앱이 보관한
/// `conversationHistory`와 최신 스냅샷을 매 요청에 다시 전달합니다.
final class GeminiRiskChatService {
    typealias RequestHandler = @MainActor (URLRequest) async throws -> GeminiInteractionResponseDTO
    typealias StreamRequestHandler = @MainActor (URLRequest) async throws -> AsyncThrowingStream<GeminiSSEEvent, Error>

    private enum Transport {
        case networkClient(NetworkClient)
        case testHandler(RequestHandler)
        case streamHandler(StreamRequestHandler)
    }

    private let transport: Transport

    init(networkClient: NetworkClient = NetworkClient()) {
        transport = .networkClient(networkClient)
    }

    init(requestHandler: @escaping RequestHandler) {
        transport = .testHandler(requestHandler)
    }

    init(streamRequestHandler: @escaping StreamRequestHandler) {
        transport = .streamHandler(streamRequestHandler)
    }

    func ask(
        question: String,
        snapshot: RiskSnapshot,
        conversationHistory: [GeminiConversationTurn] = [],
        apiKey: String? = AppConfiguration.geminiAPIKey
    ) async throws -> GeminiRiskReply {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else {
            throw GeminiRiskChatError.emptyQuestion
        }

        let input = try GeminiRiskPrompt.makeInput(
            question: question,
            snapshot: snapshot,
            conversationHistory: conversationHistory
        )
        let body = GeminiInteractionRequestDTO(input: input)
        let endpoint = try GeminiEndpoint.interaction(body: body, apiKey: apiKey)
        let request = try endpoint.makeURLrequest()

        let response: GeminiInteractionResponseDTO
        switch transport {
        case .networkClient(let networkClient):
            response = try await networkClient.request(for: request)
        case .testHandler(let requestHandler):
            response = try await requestHandler(request)
        case .streamHandler:
            // 스트리밍 전용 테스트 transport로 일반 요청을 보내는 실수를 드러냅니다.
            throw GeminiRiskChatError.missingOutput
        }

        let status = response.status ?? "unknown"
        guard status == "completed" else {
            throw GeminiRiskChatError.interactionNotCompleted(
                status: status,
                message: response.errors?.compactMap(\.message).joined(separator: "\n")
            )
        }
        guard let outputText = response.outputText else {
            throw GeminiRiskChatError.missingOutput
        }

        let answer: GeminiRiskAnswerDTO
        do {
            answer = try JSONDecoder().decode(
                GeminiRiskAnswerDTO.self,
                from: Data(outputText.utf8)
            )
        } catch {
            throw GeminiRiskChatError.invalidStructuredOutput(output: outputText)
        }

        guard !answer.answerKo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GeminiRiskChatError.invalidStructuredOutput(output: outputText)
        }
        guard answer.snapshotID == snapshot.snapshotID else {
            throw GeminiRiskChatError.snapshotMismatch(
                expected: snapshot.snapshotID,
                received: answer.snapshotID
            )
        }

        return GeminiRiskReply(interactionID: response.id, answer: answer)
    }

    /// Gemini SSE 응답을 누적하고 구조화 응답 및 `snapshot_id`를 검증한 뒤,
    /// 검증된 한국어 답변만 작은 조각으로 방출합니다.
    ///
    /// 스트림 중간의 JSON 조각은 절대로 호출자에게 노출하지 않습니다. 따라서
    /// 네트워크 응답이 잘렸거나 스냅샷이 일치하지 않으면 사용자 답변이 방출되지
    /// 않고 스트림이 오류로 종료됩니다.
    func validatedAnswerStream(
        question: String,
        snapshot: RiskSnapshot,
        conversationHistory: [GeminiConversationTurn] = [],
        apiKey: String? = AppConfiguration.geminiAPIKey,
        chunkSize: Int = 12
    ) async throws -> AsyncThrowingStream<String, Error> {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else {
            throw GeminiRiskChatError.emptyQuestion
        }
        guard chunkSize > 0 else {
            throw GeminiRiskChatError.invalidStructuredOutput(output: "")
        }

        let input = try GeminiRiskPrompt.makeInput(
            question: question,
            snapshot: snapshot,
            conversationHistory: conversationHistory
        )
        let body = GeminiInteractionRequestDTO(input: input, stream: true)
        let endpoint = try GeminiEndpoint.streamingInteraction(body: body, apiKey: apiKey)
        let request = try endpoint.makeURLrequest()
        let events = try await makeEventStream(for: request)

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let output = try await Self.collectValidatedOutput(
                        from: events,
                        expectedSnapshotID: snapshot.snapshotID
                    )
                    for chunk in Self.chunk(output.answerKo, size: chunkSize) {
                        try Task.checkCancellation()
                        continuation.yield(chunk)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

private extension GeminiRiskChatService {
    func makeEventStream(for request: URLRequest) async throws -> AsyncThrowingStream<GeminiSSEEvent, Error> {
        switch transport {
        case .streamHandler(let streamHandler):
            return try await streamHandler(request)
        case .networkClient:
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }
            guard (200..<300).contains(httpResponse.statusCode) else {
                throw Self.networkError(for: httpResponse.statusCode)
            }
            return GeminiSSEParser.stream(from: bytes)
        case .testHandler:
            // 일반 응답 전용 초기화로 스트리밍을 호출하는 실수를 즉시 드러냅니다.
            throw GeminiRiskChatError.missingOutput
        }
    }

    static func collectValidatedOutput(
        from events: AsyncThrowingStream<GeminiSSEEvent, Error>,
        expectedSnapshotID: String
    ) async throws -> GeminiRiskAnswerDTO {
        var partialJSON = ""
        var status = "unknown"
        var interactionError: String?

        for try await event in events {
            switch event.name {
            case "interaction.created":
                continue
            case "step.delta":
                let delta = try JSONDecoder().decode(
                    GeminiSSEDeltaEvent.self,
                    from: Data(event.data.utf8)
                )
                // thought/도구 조각은 수집하지 않고 model_output의 text 조각만
                // 구조화 JSON으로 누적합니다.
                if delta.delta.type == "text", let text = delta.delta.text {
                    partialJSON += text
                }
            case "interaction.completed":
                let completed = try JSONDecoder().decode(
                    GeminiSSEInteractionEvent.self,
                    from: Data(event.data.utf8)
                )
                status = completed.interaction.status ?? "unknown"
            case "error":
                let error = try? JSONDecoder().decode(
                    GeminiSSEErrorEvent.self,
                    from: Data(event.data.utf8)
                )
                interactionError = error?.error.message
                    ?? error?.error.code
                    ?? "Gemini SSE 오류"
            case "done":
                continue
            default:
                continue
            }
        }

        guard interactionError == nil else {
            throw GeminiRiskChatError.interactionNotCompleted(
                status: "failed",
                message: interactionError
            )
        }
        guard status == "completed" else {
            throw GeminiRiskChatError.interactionNotCompleted(
                status: status,
                message: nil
            )
        }
        guard !partialJSON.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GeminiRiskChatError.missingOutput
        }

        let answer: GeminiRiskAnswerDTO
        do {
            answer = try JSONDecoder().decode(
                GeminiRiskAnswerDTO.self,
                from: Data(partialJSON.utf8)
            )
        } catch {
            throw GeminiRiskChatError.invalidStructuredOutput(output: partialJSON)
        }
        guard !answer.answerKo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GeminiRiskChatError.invalidStructuredOutput(output: partialJSON)
        }
        guard answer.snapshotID == expectedSnapshotID else {
            throw GeminiRiskChatError.snapshotMismatch(
                expected: expectedSnapshotID,
                received: answer.snapshotID
            )
        }
        return answer
    }

    static func chunk(_ text: String, size: Int) -> [String] {
        var chunks: [String] = []
        var current = ""
        current.reserveCapacity(size)
        for character in text {
            current.append(character)
            if current.count >= size {
                chunks.append(current)
                current.removeAll(keepingCapacity: true)
            }
        }
        if !current.isEmpty {
            chunks.append(current)
        }
        return chunks
    }

    static func networkError(for statusCode: Int) -> NetworkError {
        switch statusCode {
        case 400: return .invalidArgument(statusCode)
        case 403: return .permissionDenied(statusCode)
        case 404: return .notFound(statusCode)
        case 429: return .resourceExhausted(statusCode)
        case 500, 503: return .serviceUnavilable(statusCode)
        case 504: return .deadlineExceeded(statusCode)
        case 500..<600: return .serverError(statusCode)
        default: return .unknown(statusCode)
        }
    }
}
