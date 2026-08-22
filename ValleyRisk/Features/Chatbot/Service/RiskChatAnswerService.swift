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

    init(chatService: GeminiChatService? = nil) {
        self.chatService = chatService ?? GeminiChatService()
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
        guard let referenceSnapshot = referenceSnapshot(
            for: question,
            snapshots: snapshots,
            selectedSnapshot: selectedSnapshot,
            previousIntents: previousIntents
        ) else {
            let fallbackSnapshot = snapshots[0]
            return RiskChatAnswer(
                text: "먼저 궁금한 계곡을 선택하거나 질문에 계곡 이름을 적어 주세요.",
                valleyID: fallbackSnapshot.valley.id,
                snapshotID: fallbackSnapshot.snapshotID,
                intents: [],
                matchSource: .local,
                needsClarification: true
            )
        }

        let resolution = RiskQuestionResolver.resolve(
            question: question,
            snapshots: snapshots,
            selectedSnapshot: referenceSnapshot,
            previousIntents: previousIntents
        )
        if case .outsideSelectedValley(let referencedValleyID) = resolution {
            let referencedName = referencedValleyID.flatMap { valleyID in
                snapshots.first(where: { $0.valley.id == valleyID })?.valley.name
            }
            let target = referencedName.map { "\($0) 정보를 보려면" } ?? "다른 계곡 정보를 보려면"
            return RiskChatAnswer(
                text: "현재 대화는 \(referenceSnapshot.valley.name)을 기준으로 합니다. \(target) 계곡을 다시 선택해 주세요.",
                valleyID: referenceSnapshot.valley.id,
                snapshotID: referenceSnapshot.snapshotID,
                intents: [],
                matchSource: .local,
                needsClarification: true
            )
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
            intents: resolvedIntents(from: resolution, fallback: previousIntents),
            matchSource: .gemini,
            needsClarification: false
        )
    }
}

private extension RiskChatAnswerService {
    func referenceSnapshot(
        for question: String,
        snapshots: [RiskSnapshot],
        selectedSnapshot: RiskSnapshot?,
        previousIntents: [RiskQuestionIntent]
    ) -> RiskSnapshot? {
        if let selectedSnapshot {
            return snapshots.first(where: { $0.valley.id == selectedSnapshot.valley.id })
        }

        switch RiskQuestionResolver.resolve(
            question: question,
            snapshots: snapshots,
            previousIntents: previousIntents
        ) {
        case .matched(let match):
            return snapshots.first(where: { $0.valley.id == match.valleyID })
        case .needsClarification(let preferredValleyID, _),
             .needsGemini(let preferredValleyID, _):
            return preferredValleyID.flatMap { valleyID in
                snapshots.first(where: { $0.valley.id == valleyID })
            }
        case .outsideSelectedValley(let referencedValleyID):
            return referencedValleyID.flatMap { valleyID in
                snapshots.first(where: { $0.valley.id == valleyID })
            }
        }
    }

    func resolvedIntents(
        from resolution: RiskQuestionResolution,
        fallback: [RiskQuestionIntent]
    ) -> [RiskQuestionIntent] {
        switch resolution {
        case .matched(let match):
            return match.intents
        case .needsGemini(_, let recognizedIntents):
            return recognizedIntents.isEmpty ? fallback : recognizedIntents
        case .needsClarification, .outsideSelectedValley:
            return fallback
        }
    }
}
