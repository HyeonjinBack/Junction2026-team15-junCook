//
//  ContentView.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import SwiftUI

enum AppTab: Hashable {
    case dashboard
    case search
    case chat
}

struct ContentView: View {
    /// API 호출 스위치입니다. UI만 볼 때는 false로 두면 목 데이터가 표시됩니다.
    private static let isAPIFetchEnabled = true

    @StateObject private var viewModel = ContentViewModel()
    @State private var selectedTab: AppTab = .dashboard
    @State private var previousTab: AppTab = .dashboard
    @State private var isChatbotPresented = false
    @State private var chatbotViewModel: ChatbotViewModel?

    private let geminiRiskChatService = GeminiRiskChatService()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $selectedTab) {
                Tab("홈", systemImage: "house.fill", value: AppTab.dashboard) {
                    // 실데이터가 오기 전에는 목 데이터를 스켈레톤으로 보여줍니다.
                    if let summary = viewModel.dashboardSummary {
                        DashBoardView(
                            summary: summary,
                            riskValleys: viewModel.riskValleyCards,
                            onRefresh: {
                                Task { await viewModel.fetchGyeongbukSummary() }
                            }
                        )
                    } else {
                        DashBoardView(
                            summary: DashboardMockData.summary,
                            riskValleys: DashboardMockData.riskValleys
                        )
                        .redacted(reason: .placeholder)
                    }
                }

                Tab("검색", systemImage: "water.waves", value: AppTab.search) {
                    // 실데이터가 오기 전에는 목 데이터로 표시합니다.
                    if viewModel.searchItems.isEmpty {
                        SearchView()
                    } else {
                        SearchView(
                            items: viewModel.searchItems,
                            regions: viewModel.searchRegions,
                            detailProvider: { item in
                                viewModel.searchDetails[item.id] ?? SearchMockData.detail(for: item)
                            }
                        )
                    }
                }

                // 챗봇 탭은 화면 전환 대신 오버레이를 띄우는 버튼으로 동작합니다.
                Tab("챗봇", systemImage: "ellipsis.message.fill", value: AppTab.chat, role: .search) {
                    
                }
            }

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
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isChatbotPresented)
        .task {
            guard Self.isAPIFetchEnabled else { return }

            // 챗봇이 쓰는 riskSnapshots는 계곡 목록 조회에서 만들어지므로 둘 다 필요합니다.
            await viewModel.fetchGyeongbukValleys()
            await viewModel.fetchGyeongbukSummary()
        }
        .onChange(of: viewModel.riskSnapshots) { _, snapshots in
            chatbotViewModel?.updateSnapshots(snapshots)
        }
        .onChange(of: selectedTab) { _, newTab in
            if newTab == .chat {
                selectedTab = previousTab
                openChatbot()
            } else {
                previousTab = newTab
            }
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
