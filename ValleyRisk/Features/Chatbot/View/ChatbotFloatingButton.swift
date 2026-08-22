//
//  ChatbotFloatingButton.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import SwiftUI

struct ChatbotFloatingButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Color.accentColor, in: Circle())
                .shadow(color: .black.opacity(0.18), radius: 12, y: 5)
        }
        .accessibilityIdentifier("chatbot-floating-button")
        .accessibilityLabel("안전 챗봇 열기")
    }
}
