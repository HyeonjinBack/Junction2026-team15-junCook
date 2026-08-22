//
//  ChatbotModels.swift
//  ValleyRisk
//

import Foundation

enum ChatbotMessageRole: String, Sendable {
    case user
    case assistant
}

struct ChatbotValleyContext: Equatable, Sendable {
    let id: String
    let name: String
}

struct ChatbotMessage: Identifiable, Equatable, Sendable {
    let id: UUID
    let role: ChatbotMessageRole
    var text: String
    var isStreaming: Bool
    let valleyContext: ChatbotValleyContext?

    init(
        id: UUID = UUID(),
        role: ChatbotMessageRole,
        text: String,
        isStreaming: Bool = false,
        valleyContext: ChatbotValleyContext? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.isStreaming = isStreaming
        self.valleyContext = valleyContext
    }
}
