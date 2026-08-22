//
//  ChatbotView.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import SwiftUI

struct ChatbotView: View {
    @ObservedObject private var viewModel: ChatbotViewModel
    private let onClose: () -> Void

    init(
        viewModel: ChatbotViewModel,
        onClose: @escaping () -> Void
    ) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
        self.onClose = onClose
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            switch viewModel.step {
            case .valleySelection:
                valleySelection
            case .quickQuestions:
                quickQuestions
            case .conversation:
                conversation
            }
        }
        .frame(maxWidth: 380, maxHeight: 620)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.2), radius: 18, y: 8)
        .onDisappear {
            viewModel.cancelStreaming()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            if viewModel.selectedSnapshot == nil {
                Image(systemName: "shield.lefthalf.filled")
                    .foregroundStyle(.tint)
            } else {
                Button {
                    viewModel.reset()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .bold))
                        .frame(width: 30, height: 30)
                        .background(.secondary.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chatbot-change-valley-button")
                .accessibilityLabel("다른 계곡 선택")
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("ValleyRisk 안전 챗봇")
                    .font(.headline)
                if let valleyName = viewModel.selectedValleyName {
                    Text(valleyName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 30, height: 30)
                    .background(.secondary.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chatbot-close-button")
            .accessibilityLabel("챗봇 닫기")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
    }

    private var valleySelection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("먼저 알고 싶은 계곡을 선택해 주세요.")
                .font(.subheadline.weight(.semibold))

            if viewModel.snapshots.isEmpty {
                ContentUnavailableView(
                    "확인 가능한 계곡이 없습니다",
                    systemImage: "mountain.2",
                    description: Text("RISK_SNAPSHOT을 준비한 뒤 다시 시도해 주세요.")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.snapshots, id: \.snapshotID) { snapshot in
                            Button {
                                viewModel.selectValley(snapshot)
                            } label: {
                                HStack {
                                    Image(systemName: "mappin.and.ellipse")
                                        .foregroundStyle(.tint)
                                    Text(snapshot.valley.name)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 13)
                                .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("chatbot-valley-\(snapshot.valley.id)")
                        }
                    }
                }
            }
        }
        .padding(18)
    }

    private var quickQuestions: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let valleyName = viewModel.selectedValleyName {
                Text("어떤 정보가 궁금하세요?")
                    .font(.subheadline.weight(.semibold))

                Text("첫 답변은 제공된 RISK_SNAPSHOT만으로 안내합니다.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(StaticChatQuestion.allCases) { question in
                            Button {
                                viewModel.selectQuickQuestion(question)
                            } label: {
                                HStack {
                                    Text(question.title(for: valleyName))
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .background(.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("chatbot-quick-question-\(question.id)")
                        }
                    }
                }
            }
        }
        .padding(18)
    }

    private var conversation: some View {
        VStack(spacing: 0) {
            messagesScrollView

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }

            inputBar
        }
    }

    private var messagesScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(viewModel.messages) { message in
                        ChatbotMessageBubble(message: message)
                            .id(message.id)
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: viewModel.messages.count) { _, _ in
                guard let id = viewModel.messages.last?.id else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(id, anchor: .bottom)
                }
            }
            .onChange(of: viewModel.messages.last?.text) { _, _ in
                guard let id = viewModel.messages.last?.id else { return }
                proxy.scrollTo(id, anchor: .bottom)
            }
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("궁금한 내용을 입력해 주세요", text: $viewModel.inputText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .accessibilityIdentifier("chatbot-input-field")

            Button {
                viewModel.sendFollowUp()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 28))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isStreaming || viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("chatbot-send-button")
            .accessibilityLabel("질문 보내기")
        }
        .padding(12)
        .background(.secondary.opacity(0.08))
    }
}

private struct ChatbotMessageBubble: View {
    let message: ChatbotMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 32) }

            HStack(alignment: .bottom, spacing: 6) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(message.text.isEmpty && message.isStreaming ? "답변을 준비하고 있어요…" : message.text)
                        .font(.subheadline)
                        .foregroundStyle(message.role == .user ? .white : .primary)
                        .textSelection(.enabled)

                    if message.role == .assistant {
                        Text(message.source.description)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                if message.isStreaming {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(message.role == .user ? .white : .secondary)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(
                message.role == .user ? Color.accentColor : Color.secondary.opacity(0.12),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )

            if message.role == .assistant { Spacer(minLength: 32) }
        }
    }
}

private extension ChatbotMessageSource {
    var description: String {
        switch self {
        case .staticRiskSnapshot:
            return "RISK_SNAPSHOT 정적 답변"
        case .localRiskSnapshot:
            return "RISK_SNAPSHOT 직접 매칭"
        case .geminiMatchedRiskSnapshot:
            return "Gemini 질문 매칭 · RISK_SNAPSHOT 직접 답변"
        }
    }
}

private struct ChatbotViewPreview: PreviewProvider {
    static var previews: some View {
        Text("ChatbotView는 RiskSnapshot과 답변 provider를 주입해 미리 봅니다.")
    }
}
