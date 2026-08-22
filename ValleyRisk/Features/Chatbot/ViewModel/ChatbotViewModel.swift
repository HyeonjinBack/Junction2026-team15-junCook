//
//  ChatbotViewModel.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation
import Combine

@MainActor
final class ChatbotViewModel: ObservableObject {
    @Published private(set) var snapshots: [RiskSnapshot]
    @Published private(set) var step: ChatbotStep = .valleySelection
    @Published private(set) var selectedSnapshot: RiskSnapshot?
    @Published private(set) var messages: [ChatbotMessage] = []
    @Published var inputText = ""
    @Published private(set) var isStreaming = false
    @Published var errorMessage: String?

    private let staticAnswerProvider: ChatbotStaticAnswerProvider
    private let streamAnswerProvider: ChatbotStreamAnswerProvider
    private var conversationHistory: [GeminiConversationTurn] = []
    private var streamTask: Task<Void, Never>?

    init(
        snapshots: [RiskSnapshot],
        staticAnswerProvider: @escaping ChatbotStaticAnswerProvider,
        streamAnswerProvider: @escaping ChatbotStreamAnswerProvider
    ) {
        self.snapshots = snapshots
        self.staticAnswerProvider = staticAnswerProvider
        self.streamAnswerProvider = streamAnswerProvider
    }

    deinit {
        streamTask?.cancel()
    }

    var selectedValleyName: String? {
        selectedSnapshot?.valley.name
    }

    func updateSnapshots(_ snapshots: [RiskSnapshot]) {
        self.snapshots = snapshots

        guard let selectedSnapshot else { return }
        guard let updatedSnapshot = snapshots.first(where: {
            $0.valley.id == selectedSnapshot.valley.id
        }) else {
            reset()
            return
        }

        if updatedSnapshot.snapshotID != selectedSnapshot.snapshotID, isStreaming {
            streamTask?.cancel()
            streamTask = nil
            isStreaming = false
            if let index = messages.lastIndex(where: { $0.isStreaming }) {
                messages.remove(at: index)
            }
            errorMessage = "안전 정보가 갱신되어 이전 답변 생성을 중단했습니다. 다시 질문해 주세요."
        }

        self.selectedSnapshot = updatedSnapshot
    }

    func selectValley(_ snapshot: RiskSnapshot) {
        cancelStreaming()
        selectedSnapshot = snapshot
        step = .quickQuestions
        messages = []
        conversationHistory = []
        inputText = ""
        errorMessage = nil
    }

    func reset() {
        cancelStreaming()
        step = .valleySelection
        selectedSnapshot = nil
        messages = []
        conversationHistory = []
        inputText = ""
        errorMessage = nil
    }

    /// Gemini 호출 없이 RISK_SNAPSHOT을 기반으로 첫 답변을 생성합니다.
    func selectQuickQuestion(_ question: StaticChatQuestion) {
        guard let snapshot = selectedSnapshot, !isStreaming else { return }

        let questionText = question.title(for: snapshot.valley.name)
        let answerText = staticAnswerProvider(question, snapshot)

        messages.append(
            ChatbotMessage(
                role: .user,
                text: questionText,
                source: .staticRiskSnapshot
            )
        )
        messages.append(
            ChatbotMessage(
                role: .assistant,
                text: answerText,
                source: .staticRiskSnapshot
            )
        )

        conversationHistory.append(
            GeminiConversationTurn(role: .user, text: questionText)
        )
        conversationHistory.append(
            GeminiConversationTurn(role: .assistant, text: answerText)
        )
        step = .conversation
    }

    func sendFollowUp() {
        let question = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isStreaming, let snapshot = selectedSnapshot else { return }

        inputText = ""
        errorMessage = nil
        messages.append(
            ChatbotMessage(
                role: .user,
                text: question,
                source: .geminiRiskSnapshot
            )
        )

        let assistantID = UUID()
        messages.append(
            ChatbotMessage(
                id: assistantID,
                role: .assistant,
                text: "",
                source: .geminiRiskSnapshot,
                isStreaming: true
            )
        )

        isStreaming = true
        let history = conversationHistory

        streamTask = Task { [weak self] in
            guard let self else { return }

            do {
                let stream = try await self.streamAnswerProvider(question, snapshot, history)
                for try await chunk in stream {
                    try Task.checkCancellation()
                    self.append(chunk: chunk, to: assistantID)
                    try await Task.sleep(nanoseconds: 35_000_000)
                }

                try Task.checkCancellation()
                self.finishStreaming(
                    assistantID: assistantID,
                    question: question
                )
            } catch is CancellationError {
                self.cancelledStreaming(assistantID: assistantID)
            } catch {
                self.failStreaming(
                    assistantID: assistantID,
                    message: error.localizedDescription
                )
            }
        }
    }

    func cancelStreaming() {
        streamTask?.cancel()
        streamTask = nil

        guard isStreaming else { return }
        isStreaming = false
        if let index = messages.lastIndex(where: { $0.isStreaming }) {
            messages[index].isStreaming = false
        }
    }

    private func append(chunk: String, to assistantID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == assistantID }) else { return }
        messages[index].text += chunk
    }

    private func finishStreaming(assistantID: UUID, question: String) {
        guard let index = messages.firstIndex(where: { $0.id == assistantID }) else {
            isStreaming = false
            streamTask = nil
            return
        }

        messages[index].isStreaming = false
        conversationHistory.append(
            GeminiConversationTurn(role: .user, text: question)
        )
        conversationHistory.append(
            GeminiConversationTurn(role: .assistant, text: messages[index].text)
        )
        isStreaming = false
        streamTask = nil
    }

    private func cancelledStreaming(assistantID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == assistantID }) else {
            isStreaming = false
            streamTask = nil
            return
        }

        messages[index].isStreaming = false
        isStreaming = false
        streamTask = nil
    }

    private func failStreaming(assistantID: UUID, message: String) {
        guard let index = messages.firstIndex(where: { $0.id == assistantID }) else {
            isStreaming = false
            streamTask = nil
            errorMessage = message
            return
        }

        // 오류가 난 스트림의 일부 문장은 완결된 안전 답변으로 남기지 않습니다.
        messages.remove(at: index)
        errorMessage = message
        isStreaming = false
        streamTask = nil
    }
}
