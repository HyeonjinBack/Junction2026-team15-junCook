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
}

struct ContentView: View {
    /// API 호출 스위치입니다. UI만 볼 때는 false로 두면 목 데이터가 표시됩니다.
    private static let isAPIFetchEnabled = true

    @StateObject private var viewModel = ContentViewModel()
    @State private var selectedTab: AppTab = .dashboard
    @State private var isChatbotPresented = false
    /// 스플래시가 끝나면 true가 되어 본 화면이 드러납니다.
    @State private var isSplashDone = false
    @State private var chatbotViewModel: ChatbotViewModel?
    /// 키보드가 떠 있는 동안에는 챗봇 버튼을 시스템 탭바와 함께 숨깁니다.
    @State private var isKeyboardVisible = false

    private let riskChatAnswerService = RiskChatAnswerService()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $selectedTab) {
                Tab("홈", systemImage: "house.fill", value: AppTab.dashboard) {
                    // 실데이터가 오기 전에는 목 데이터를 스켈레톤으로 보여줍니다.
                    NavigationStack {
                        Group {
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
                        .toolbar(.hidden, for: .tabBar)
                        .navigationDestination(for: RiskValleyCardDisplay.self) { card in
                            // 상세 표시 값은 계곡 이름(card.id) 키로 이미 만들어져 있습니다.
                            if let detail = viewModel.searchDetails[card.id] {
                                ValleyDetailView(detail: detail)
                            }
                        }
                    }
                }

                Tab("검색", systemImage: "water.waves", value: AppTab.search) {
                    // 실데이터가 오기 전에는 목 데이터로 표시합니다.
                    Group {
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
                    .toolbar(.hidden, for: .tabBar)
                }
            }
            .safeAreaInset(edge: .bottom) {
                // Figma(235:4351)를 그대로 그린 커스텀 Liquid Glass 탭바입니다.
                // safeAreaInset이라 스크롤 인셋과 터치 영역을 시스템이 보장합니다.
                // 키보드가 뜨면 함께 숨습니다.
                if !isKeyboardVisible {
                    CustomTabBar(selectedTab: $selectedTab, onChatTap: openChatbot)
                        .frame(maxWidth: .infinity)
                        .transition(.opacity)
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

            // 스플래시는 모든 화면 위를 덮고, 끝나면 바로 홈이 나타납니다.
            if !isSplashDone {
                SplashView {
                    isSplashDone = true
                }
                .zIndex(10)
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
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) { isKeyboardVisible = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) { isKeyboardVisible = false }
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
            followUpAnswerProvider: { question, snapshots, snapshot, previousIntents in
                try await riskChatAnswerService.answer(
                    question: question,
                    snapshots: snapshots,
                    selectedSnapshot: snapshot,
                    previousIntents: previousIntents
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
