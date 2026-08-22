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

struct ChatbotValleyContext: Equatable, Sendable {
    let id: String
    let name: String
}

struct ChatbotMessage: Identifiable, Equatable, Sendable {
    let id: UUID
    let role: ChatbotMessageRole
    var text: String
    var source: ChatbotMessageSource
    var isStreaming: Bool
    let valleyContext: ChatbotValleyContext?

    init(
        id: UUID = UUID(),
        role: ChatbotMessageRole,
        text: String,
        source: ChatbotMessageSource,
        isStreaming: Bool = false,
        valleyContext: ChatbotValleyContext? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.source = source
        self.isStreaming = isStreaming
        self.valleyContext = valleyContext
    }
}

enum ChatbotStep: Equatable, Sendable {
    case discovery
    case conversation
}

typealias ChatbotFollowUpAnswerProvider = (
    String,
    [RiskSnapshot],
    RiskSnapshot?,
    [RiskQuestionIntent]
) async throws -> RiskChatAnswer
