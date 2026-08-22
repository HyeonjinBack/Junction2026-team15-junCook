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
}

extension RiskChatAnswerError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .noSnapshots:
            return "질문에 사용할 계곡 안전 정보가 없습니다."
        case .matchedValleyMissing:
            return "질문과 연결된 계곡의 최신 안전 정보를 찾을 수 없습니다."
        case .snapshotChanged:
            return "답변을 준비하는 동안 안전 정보가 갱신되었습니다. 최신 정보로 다시 질문해 주세요."
        }
    }
}

/// 질문을 먼저 로컬 규칙으로 연결하고, 확정할 수 없을 때만 Gemini를 사용합니다.
///
/// Gemini에는 계곡 ID/이름과 의도 enum만 전달합니다. 실제 사용자 답변은 항상
/// `RiskSnapshotQueryAnswerBuilder`가 최신 `RiskSnapshot` 값으로 생성합니다.
@MainActor
final class RiskChatAnswerService {
    private let matcher: GeminiRiskQuestionMatchingService

    init(matcher: GeminiRiskQuestionMatchingService? = nil) {
        self.matcher = matcher ?? GeminiRiskQuestionMatchingService()
    }

    func answer(
        question: String,
        snapshots: [RiskSnapshot],
        selectedSnapshot: RiskSnapshot,
        previousIntents: [RiskQuestionIntent]
    ) async throws -> RiskChatAnswer {
        guard !snapshots.isEmpty else { throw RiskChatAnswerError.noSnapshots }

        switch RiskQuestionResolver.resolve(
            question: question,
            snapshots: snapshots,
            selectedSnapshot: selectedSnapshot,
            previousIntents: previousIntents
        ) {
        case .matched(let match):
            return try makeAnswer(for: match, snapshots: snapshots, source: .local)

        case .needsClarification(let preferredValleyID, let kind):
            let preferredSnapshot = preferredValleyID.flatMap { valleyID in
                snapshots.first(where: { $0.valley.id == valleyID })
            }
            let snapshot = preferredSnapshot ?? selectedSnapshot
            return localClarificationAnswer(kind: kind, snapshot: snapshot)

        case .needsGemini(let preferredValleyID, let recognizedIntents):
            return try await geminiMatchedAnswer(
                question: question,
                snapshots: snapshots,
                selectedSnapshot: selectedSnapshot,
                previousIntents: previousIntents,
                preferredValleyID: preferredValleyID,
                recognizedIntents: recognizedIntents
            )
        }
    }
}

private extension RiskChatAnswerService {
    func geminiMatchedAnswer(
        question: String,
        snapshots: [RiskSnapshot],
        selectedSnapshot: RiskSnapshot,
        previousIntents: [RiskQuestionIntent],
        preferredValleyID: String?,
        recognizedIntents: [RiskQuestionIntent]
    ) async throws -> RiskChatAnswer {
        let candidateSnapshots: [RiskSnapshot]
        if let preferredValleyID,
           let preferred = snapshots.first(where: { $0.valley.id == preferredValleyID }) {
            candidateSnapshots = [preferred]
        } else {
            candidateSnapshots = snapshots
        }
        let candidates = candidateSnapshots.map {
            GeminiRiskValleyCandidateDTO(id: $0.valley.id, name: $0.valley.name)
        }
        let selectedCandidate = candidateSnapshots.first(where: {
            $0.valley.id == (preferredValleyID ?? selectedSnapshot.valley.id)
        }) ?? selectedSnapshot
        let selectedValley = GeminiRiskValleyCandidateDTO(
            id: selectedCandidate.valley.id,
            name: selectedCandidate.valley.name
        )

        let result: GeminiRiskQuestionMatchDTO
        do {
            result = try await matcher.match(
                question: question,
                selectedValley: selectedValley,
                candidates: candidates,
                previousIntents: previousIntents
            )
        } catch let error as GeminiRiskQuestionMatchingError {
            if case .clarificationRequired = error {
                return geminiClarificationAnswer(selectedSnapshot: selectedSnapshot)
            }
            throw error
        }

        guard let match = result.domainMatch else {
            return geminiClarificationAnswer(selectedSnapshot: selectedSnapshot)
        }
        let mergedIntents = (recognizedIntents + match.intents).reduce(
            into: [RiskQuestionIntent]()
        ) { intents, intent in
            if !intents.contains(intent) { intents.append(intent) }
        }
        let mergedMatch = RiskQuestionMatch(
            valleyID: match.valleyID,
            intents: mergedIntents,
            confidence: match.confidence
        )
        return try makeAnswer(for: mergedMatch, snapshots: snapshots, source: .gemini)
    }

    func makeAnswer(
        for match: RiskQuestionMatch,
        snapshots: [RiskSnapshot],
        source: RiskQuestionMatchSource
    ) throws -> RiskChatAnswer {
        guard let snapshot = snapshots.first(where: { $0.valley.id == match.valleyID }) else {
            throw RiskChatAnswerError.matchedValleyMissing(match.valleyID)
        }

        return RiskChatAnswer(
            text: RiskSnapshotQueryAnswerBuilder.answer(for: match, snapshot: snapshot),
            valleyID: snapshot.valley.id,
            snapshotID: snapshot.snapshotID,
            intents: match.intents,
            matchSource: source,
            needsClarification: false
        )
    }

    func localClarificationAnswer(
        kind: RiskQuestionClarificationKind,
        snapshot: RiskSnapshot
    ) -> RiskChatAnswer {
        let text: String
        switch kind {
        case .waterLevelKind:
            text = "'수위'는 서로 다른 데이터입니다. 관측소 수위, \(snapshot.valley.name)의 계곡 추정 수위, 예측 수위 중 어떤 값을 확인할지 구체적으로 질문해 주세요. 실제 수심은 수위와 다른 항목입니다."
        case .valleySelection:
            text = "같은 이름의 계곡이 둘 이상이어서 질문할 계곡을 확정할 수 없습니다. 계곡 선택 화면에서 원하는 계곡을 다시 선택해 주세요."
        }

        return RiskChatAnswer(
            text: text,
            valleyID: snapshot.valley.id,
            snapshotID: snapshot.snapshotID,
            intents: [],
            matchSource: .local,
            needsClarification: true
        )
    }

    func geminiClarificationAnswer(selectedSnapshot: RiskSnapshot) -> RiskChatAnswer {
        RiskChatAnswer(
            text: "질문을 안전 정보 항목과 정확히 연결하지 못했습니다. \(selectedSnapshot.valley.name)의 실제 수심, 관측소 수위, 계곡 추정 수위, 예측 수위, 기상 상태 또는 위험등급 중에서 다시 질문해 주세요.",
            valleyID: selectedSnapshot.valley.id,
            snapshotID: selectedSnapshot.snapshotID,
            intents: [],
            matchSource: .gemini,
            needsClarification: true
        )
    }
}
