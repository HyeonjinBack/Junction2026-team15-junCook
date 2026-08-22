//
//  ContentView.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = ContentViewModel()
    @State private var isChatbotPresented = false
    @State private var chatbotViewModel: ChatbotViewModel?

    private let geminiRiskChatService = GeminiRiskChatService()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if isChatbotPresented, let chatbotViewModel {
                Color.black.opacity(0.12)
                    .ignoresSafeArea()
                    .onTapGesture {
                        closeChatbot()
                    }

                ChatbotView(
                    viewModel: chatbotViewModel,
                    onClose: closeChatbot
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 88)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                ChatbotFloatingButton {
                    openChatbot()
                }
                .padding(.trailing, 20)
                .padding(.bottom, 24)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isChatbotPresented)
        .task {
            // 챗봇이 쓰는 riskSnapshots는 계곡 목록 조회에서 만들어지므로 둘 다 필요합니다.
            await viewModel.fetchGyeongbukValleys()
            await viewModel.fetchGyeongbukSummary()
        }
        .onChange(of: viewModel.riskSnapshots) { _, snapshots in
            chatbotViewModel?.updateSnapshots(snapshots)
        }
    }

    private func openChatbot() {
        let chatViewModel = ChatbotViewModel(
            snapshots: viewModel.riskSnapshots,
            staticAnswerProvider: { question, snapshot in
                RiskSnapshotStaticAnswerBuilder.answer(
                    for: question,
                    snapshot: snapshot
                )
            },
            streamAnswerProvider: { question, snapshot, history in
                try await geminiRiskChatService.validatedAnswerStream(
                    question: question,
                    snapshot: snapshot,
                    conversationHistory: history
                )
            }
        )

        chatbotViewModel = chatViewModel
        isChatbotPresented = true
    }

    private func closeChatbot() {
        chatbotViewModel?.cancelStreaming()
        isChatbotPresented = false
        chatbotViewModel = nil
    }
}

private struct ContentViewPreview: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
