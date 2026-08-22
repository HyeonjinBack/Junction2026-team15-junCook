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
    @Published private(set) var selectedSnapshot: RiskSnapshot?
    @Published private(set) var messages: [ChatbotMessage] = []
    @Published var inputText = ""
    @Published private(set) var isRequesting = false
    @Published var errorMessage: String?

    @Published private(set) var valleyDetailTexts: [String: String]
    private let chatService: GeminiChatService
    private var requestTask: Task<Void, Never>?
    private var activeRequestID: UUID?

    init(
        snapshots: [RiskSnapshot],
        valleyDetailTexts: [String: String],
        chatService: GeminiChatService? = nil
    ) {
        self.snapshots = snapshots
        self.valleyDetailTexts = valleyDetailTexts
        self.chatService = chatService ?? GeminiChatService()
    }

    deinit {
        requestTask?.cancel()
    }

    var selectedValleyName: String? {
        selectedSnapshot?.valley.name
    }

    var isSelectedValleyDetailAvailable: Bool {
        guard let selectedSnapshot else { return false }
        return valleyDetailTexts[selectedSnapshot.valley.id] != nil
    }

    var canSend: Bool {
        selectedSnapshot != nil
            && isSelectedValleyDetailAvailable
            && !isRequesting
            && !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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

        self.selectedSnapshot = updatedSnapshot
    }

    func updateValleyDetailTexts(_ valleyDetailTexts: [String: String]) {
        self.valleyDetailTexts = valleyDetailTexts
    }

    func selectValley(_ snapshot: RiskSnapshot) {
        cancelRequest()
        selectedSnapshot = snapshot
        messages = []
        inputText = ""
        errorMessage = nil
    }

    func reset() {
        cancelRequest()
        selectedSnapshot = nil
        messages = []
        inputText = ""
        errorMessage = nil
    }

    func sendMessage() {
        guard canSend, let selectedSnapshot else { return }
        guard let valleyDetailText = valleyDetailTexts[selectedSnapshot.valley.id] else {
            errorMessage = GeminiChatError.missingValleyDetail.localizedDescription
            return
        }

        let question = inputText
        inputText = ""
        errorMessage = nil

        messages.append(
            ChatbotMessage(
                role: .user,
                text: question,
                valleyContext: ChatbotValleyContext(
                    id: selectedSnapshot.valley.id,
                    name: selectedSnapshot.valley.name
                )
            )
        )

        let assistantID = UUID()
        messages.append(
            ChatbotMessage(
                id: assistantID,
                role: .assistant,
                text: "",
                isStreaming: true
            )
        )

        let requestID = UUID()
        activeRequestID = requestID
        isRequesting = true

        requestTask = Task { [weak self] in
            guard let self else { return }

            do {
                let answer = try await self.chatService.answer(
                    question: question,
                    valleyDetailText: valleyDetailText
                )
                try Task.checkCancellation()
                guard self.activeRequestID == requestID else { return }
                guard self.selectedSnapshot?.valley.id == selectedSnapshot.valley.id else {
                    throw CancellationError()
                }

                self.finishRequest(assistantID: assistantID, answer: answer)
            } catch is CancellationError {
                self.cancelledRequest(assistantID: assistantID, requestID: requestID)
            } catch {
                self.failRequest(
                    assistantID: assistantID,
                    requestID: requestID,
                    message: error.localizedDescription
                )
            }
        }
    }

    func cancelRequest() {
        activeRequestID = nil
        requestTask?.cancel()
        requestTask = nil
        isRequesting = false

        if let index = messages.lastIndex(where: { $0.isStreaming }) {
            messages.remove(at: index)
        }
    }
}

private extension ChatbotViewModel {
    func finishRequest(assistantID: UUID, answer: String) {
        if let index = messages.firstIndex(where: { $0.id == assistantID }) {
            messages[index].text = answer
            messages[index].isStreaming = false
        }
        activeRequestID = nil
        requestTask = nil
        isRequesting = false
    }

    func cancelledRequest(assistantID: UUID, requestID: UUID) {
        guard activeRequestID == requestID else { return }
        if let index = messages.firstIndex(where: { $0.id == assistantID }) {
            messages.remove(at: index)
        }
        activeRequestID = nil
        requestTask = nil
        isRequesting = false
    }

    func failRequest(assistantID: UUID, requestID: UUID, message: String) {
        guard activeRequestID == requestID else { return }
        if let index = messages.firstIndex(where: { $0.id == assistantID }) {
            messages.remove(at: index)
        }
        errorMessage = message
        activeRequestID = nil
        requestTask = nil
        isRequesting = false
    }
}
