//
//  ChatbotModels.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

enum ChatbotMessageRole: String, Sendable {
    case user
    case assistant
}

enum ChatbotMessageSource: String, Sendable {
    case staticRiskSnapshot
    case localRiskSnapshot
    case geminiMatchedRiskSnapshot
}

struct ChatbotMessage: Identifiable, Equatable, Sendable {
    let id: UUID
    let role: ChatbotMessageRole
    var text: String
    var source: ChatbotMessageSource
    var isStreaming: Bool

    init(
        id: UUID = UUID(),
        role: ChatbotMessageRole,
        text: String,
        source: ChatbotMessageSource,
        isStreaming: Bool = false
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.source = source
        self.isStreaming = isStreaming
    }
}

enum ChatbotStep: Equatable, Sendable {
    case valleySelection
    case quickQuestions
    case conversation
}

/// 정적 답변과 자연어 후속 질문 해석을 화면 밖에서 주입하기 위한 계약입니다.
///
/// `staticAnswerProvider`는 반드시 전달받은 `RiskSnapshot`에 있는 값만 사용해야 하며,
/// 후속 질문 provider의 답변도 앱의 `RiskSnapshotQueryAnswerBuilder`가 생성해야 합니다.
typealias ChatbotStaticAnswerProvider = (
    StaticChatQuestion,
    RiskSnapshot
) -> String

typealias ChatbotFollowUpAnswerProvider = (
    String,
    [RiskSnapshot],
    RiskSnapshot,
    [RiskQuestionIntent]
) async throws -> RiskChatAnswer
