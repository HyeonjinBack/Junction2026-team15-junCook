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
            Image(systemName: "ellipsis.message.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.appBlue)
                .frame(width: 58, height: 58)
                .glassEffect(.regular.interactive(), in: Circle())
        }
        .accessibilityIdentifier("chatbot-floating-button")
        .accessibilityLabel("안전 챗봇 열기")
    }
}
