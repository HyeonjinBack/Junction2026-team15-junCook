//
//  RiskChatAnswerService.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated enum RiskQuestionMatchSource: String, Equatable, Sendable {
    case local
    case gemini
}

nonisolated struct RiskChatAnswer: Equatable, Sendable {
    let text: String
    let valleyID: String
    let snapshotID: String
    let intents: [RiskQuestionIntent]
    let matchSource: RiskQuestionMatchSource
    let needsClarification: Bool
}

nonisolated enum RiskChatAnswerError: Error, Sendable {
    case noSnapshots
    case matchedValleyMissing(String)
    case snapshotChanged
    case answerOutsideSelectedValley
}

extension RiskChatAnswerError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .noSnapshots:
            return "질문에 사용할 계곡 정보가 없습니다."
        case .matchedValleyMissing:
            return "질문과 연결된 계곡 정보를 찾을 수 없습니다."
        case .snapshotChanged:
            return "답변을 준비하는 동안 계곡 정보가 갱신되었습니다. 다시 질문해 주세요."
        case .answerOutsideSelectedValley:
            return "선택한 계곡과 다른 문맥의 답변은 표시할 수 없습니다."
        }
    }
}

/// 질문의 대상 계곡을 고정하고 해당 계곡의 최신 메타데이터와 함께 Gemini에 전달합니다.
@MainActor
final class RiskChatAnswerService {
    private let chatService: GeminiChatService
    private let matcher: GeminiRiskQuestionMatchingService

    init(
        chatService: GeminiChatService? = nil,
        matcher: GeminiRiskQuestionMatchingService? = nil
    ) {
        self.chatService = chatService ?? GeminiChatService()
        self.matcher = matcher ?? GeminiRiskQuestionMatchingService()
    }

    func answer(
        question: String,
        snapshots: [RiskSnapshot],
        selectedSnapshot: RiskSnapshot?,
        previousIntents: [RiskQuestionIntent]
    ) async throws -> RiskChatAnswer {
        guard !snapshots.isEmpty else {
            throw RiskChatAnswerError.noSnapshots
        }
        let lockedSnapshot = selectedSnapshot.flatMap { selected in
            snapshots.first(where: { $0.valley.id == selected.valley.id })
        }
        let candidates = snapshots.map {
            GeminiRiskValleyCandidateDTO(id: $0.valley.id, name: $0.valley.name)
        }
        let selectedValley = lockedSnapshot.map {
            GeminiRiskValleyCandidateDTO(id: $0.valley.id, name: $0.valley.name)
        }

        let routing: GeminiRiskQuestionMatchDTO
        do {
            routing = try await matcher.match(
                question: question,
                selectedValley: selectedValley,
                candidates: candidates,
                previousIntents: previousIntents
            )
        } catch let error as GeminiRiskQuestionMatchingError {
            guard case .clarificationRequired = error else { throw error }
            return clarificationAnswer(
                snapshots: snapshots,
                lockedSnapshot: lockedSnapshot,
                referencedValleyID: nil
            )
        }

        if routing.needsClarification {
            return clarificationAnswer(
                snapshots: snapshots,
                lockedSnapshot: lockedSnapshot,
                referencedValleyID: routing.matchedValleyID
            )
        }

        let referenceSnapshot: RiskSnapshot
        if routing.scope == .outOfScope {
            referenceSnapshot = lockedSnapshot ?? snapshots[0]
        } else {
            guard let matchedValleyID = routing.matchedValleyID else {
                return clarificationAnswer(
                    snapshots: snapshots,
                    lockedSnapshot: lockedSnapshot,
                    referencedValleyID: nil
                )
            }
            if let lockedSnapshot, matchedValleyID != lockedSnapshot.valley.id {
                return clarificationAnswer(
                    snapshots: snapshots,
                    lockedSnapshot: lockedSnapshot,
                    referencedValleyID: matchedValleyID
                )
            }
            guard let matchedSnapshot = snapshots.first(where: {
                $0.valley.id == matchedValleyID
            }) else {
                throw RiskChatAnswerError.matchedValleyMissing(matchedValleyID)
            }
            referenceSnapshot = matchedSnapshot
        }

        let text = try await chatService.answer(
            question: question,
            snapshot: referenceSnapshot,
            previousIntents: previousIntents
        )

        return RiskChatAnswer(
            text: text,
            valleyID: referenceSnapshot.valley.id,
            snapshotID: referenceSnapshot.snapshotID,
            intents: routing.intents,
            matchSource: .gemini,
            needsClarification: false
        )
    }
}

private extension RiskChatAnswerService {
    func clarificationAnswer(
        snapshots: [RiskSnapshot],
        lockedSnapshot: RiskSnapshot?,
        referencedValleyID: String?
    ) -> RiskChatAnswer {
        let referenceSnapshot = lockedSnapshot ?? snapshots[0]
        let text: String

        if let lockedSnapshot,
           let referencedValleyID,
           referencedValleyID != lockedSnapshot.valley.id {
            let referencedName = snapshots.first(where: {
                $0.valley.id == referencedValleyID
            })?.valley.name
            let target = referencedName.map { "\($0) 정보를 보려면" }
                ?? "다른 계곡 정보를 보려면"
            text = "현재 대화는 \(lockedSnapshot.valley.name)을 기준으로 합니다. \(target) 계곡을 다시 선택해 주세요."
        } else if lockedSnapshot != nil {
            text = "현재 대화는 \(referenceSnapshot.valley.name)을 기준으로 합니다. 다른 계곡 정보를 보려면 계곡을 다시 선택해 주세요. 현재 계곡에 대한 질문이라면 확인하려는 정보나 안전 항목을 조금 더 구체적으로 적어 주세요."
        } else {
            text = "먼저 궁금한 계곡을 선택하거나 질문에 계곡 이름을 적어 주세요."
        }

        return RiskChatAnswer(
            text: text,
            valleyID: referenceSnapshot.valley.id,
            snapshotID: referenceSnapshot.snapshotID,
            intents: [],
            matchSource: .local,
            needsClarification: true
        )
    }
}
