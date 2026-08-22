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
    private let followUpAnswerProvider: ChatbotFollowUpAnswerProvider
    private(set) var previousIntents: [RiskQuestionIntent] = []
    private var streamTask: Task<Void, Never>?
    private var activeRequestID: UUID?

    init(
        snapshots: [RiskSnapshot],
        staticAnswerProvider: @escaping ChatbotStaticAnswerProvider,
        followUpAnswerProvider: @escaping ChatbotFollowUpAnswerProvider
    ) {
        self.snapshots = snapshots
        self.staticAnswerProvider = staticAnswerProvider
        self.followUpAnswerProvider = followUpAnswerProvider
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

        if updatedSnapshot.snapshotID != selectedSnapshot.snapshotID {
            let wasStreaming = isStreaming
            cancelStreaming()
            previousIntents = []
            if wasStreaming {
                errorMessage = "안전 정보가 갱신되어 이전 답변 생성을 중단했습니다. 다시 질문해 주세요."
            }
        }

        self.selectedSnapshot = updatedSnapshot
    }

    func selectValley(_ snapshot: RiskSnapshot) {
        cancelStreaming()
        selectedSnapshot = snapshot
        step = .quickQuestions
        messages = []
        previousIntents = []
        inputText = ""
        errorMessage = nil
    }

    func reset() {
        cancelStreaming()
        step = .valleySelection
        selectedSnapshot = nil
        messages = []
        previousIntents = []
        inputText = ""
        errorMessage = nil
    }

    /// 첫 질문은 Gemini를 호출하지 않고 RISK_SNAPSHOT 값만 사용합니다.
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

        previousIntents = question.riskQuestionIntents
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
                source: .localRiskSnapshot
            )
        )

        let assistantID = UUID()
        messages.append(
            ChatbotMessage(
                id: assistantID,
                role: .assistant,
                text: "",
                source: .localRiskSnapshot,
                isStreaming: true
            )
        )

        isStreaming = true
        let requestID = UUID()
        activeRequestID = requestID
        let currentSnapshots = snapshots
        let currentIntents = previousIntents

        streamTask = Task { [weak self] in
            guard let self else { return }

            do {
                let answer = try await self.followUpAnswerProvider(
                    question,
                    currentSnapshots,
                    snapshot,
                    currentIntents
                )
                try Task.checkCancellation()
                guard self.activeRequestID == requestID else { return }

                guard let matchedSnapshot = self.snapshots.first(where: {
                    $0.valley.id == answer.valleyID
                }), matchedSnapshot.snapshotID == answer.snapshotID else {
                    throw RiskChatAnswerError.snapshotChanged
                }
                self.selectedSnapshot = matchedSnapshot

                self.setSource(
                    answer.matchSource == .gemini
                        ? .geminiMatchedRiskSnapshot
                        : .localRiskSnapshot,
                    for: assistantID
                )

                for chunk in Self.chunks(answer.text, size: 12) {
                    try Task.checkCancellation()
                    guard self.activeRequestID == requestID else { return }
                    self.append(chunk: chunk, to: assistantID)
                    try await Task.sleep(nanoseconds: 35_000_000)
                }

                try Task.checkCancellation()
                guard self.activeRequestID == requestID else { return }
                self.finishStreaming(
                    assistantID: assistantID,
                    intents: answer.intents,
                    needsClarification: answer.needsClarification
                )
            } catch is CancellationError {
                self.cancelledStreaming(assistantID: assistantID, requestID: requestID)
            } catch {
                self.failStreaming(
                    assistantID: assistantID,
                    requestID: requestID,
                    message: error.localizedDescription
                )
            }
        }
    }

    func cancelStreaming() {
        activeRequestID = nil
        streamTask?.cancel()
        streamTask = nil

        guard isStreaming else { return }
        isStreaming = false
        if let index = messages.lastIndex(where: { $0.isStreaming }) {
            messages.remove(at: index)
        }
    }
}

private extension ChatbotViewModel {
    func setSource(_ source: ChatbotMessageSource, for assistantID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == assistantID }) else { return }
        messages[index].source = source
    }

    func append(chunk: String, to assistantID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == assistantID }) else { return }
        messages[index].text += chunk
    }

    func finishStreaming(
        assistantID: UUID,
        intents: [RiskQuestionIntent],
        needsClarification: Bool
    ) {
        guard let index = messages.firstIndex(where: { $0.id == assistantID }) else {
            finishRequest()
            return
        }

        messages[index].isStreaming = false
        if needsClarification {
            previousIntents = []
        } else if !intents.isEmpty {
            previousIntents = intents
        }
        finishRequest()
    }

    func cancelledStreaming(assistantID: UUID, requestID: UUID) {
        guard activeRequestID == requestID else { return }
        if let index = messages.firstIndex(where: { $0.id == assistantID }) {
            messages.remove(at: index)
        }
        finishRequest()
    }

    func failStreaming(assistantID: UUID, requestID: UUID, message: String) {
        guard activeRequestID == requestID else { return }
        if let index = messages.firstIndex(where: { $0.id == assistantID }) {
            messages.remove(at: index)
        }
        errorMessage = message
        finishRequest()
    }

    func finishRequest() {
        activeRequestID = nil
        isStreaming = false
        streamTask = nil
    }

    static func chunks(_ text: String, size: Int) -> [String] {
        guard size > 0 else { return [text] }
        var chunks: [String] = []
        var current = ""

        for character in text {
            current.append(character)
            if current.count >= size {
                chunks.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            chunks.append(current)
        }
        return chunks
    }
}

private extension StaticChatQuestion {
    var riskQuestionIntents: [RiskQuestionIntent] {
        switch self {
        case .waterDepth:
            return [.actualDepth]
        case .weather:
            return [.precipitationType, .rainfall, .temperature, .windSpeed]
        case .minMaxWaterDepth:
            return [.actualDepthRange]
        case .waterLevelForecast:
            return [.waterLevelPredictions]
        case .currentRisk:
            return [.riskAssessment]
        case .recommendedAction:
            return [.recommendedActions]
        }
    }
}
