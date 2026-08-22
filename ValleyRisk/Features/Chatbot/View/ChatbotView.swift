//
//  ChatbotView.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import SwiftUI

struct ChatbotView: View {
    private static let messageListBottomID = "chatbot-message-list-bottom"

    @ObservedObject private var viewModel: ChatbotViewModel
    @FocusState private var isInputFocused: Bool

    private let valleyRegionLabels: [String: String]
    private let onClose: () -> Void

    init(
        viewModel: ChatbotViewModel,
        valleyRegionLabels: [String: String] = [:],
        onClose: @escaping () -> Void
    ) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
        self.valleyRegionLabels = valleyRegionLabels
        self.onClose = onClose
    }

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                closeToolbar

                if viewModel.messages.isEmpty {
                    discoveryContent
                } else {
                    messagesContent
                }

                composer
            }
        }
        .onChange(of: viewModel.selectedSnapshot?.snapshotID) { _, snapshotID in
            guard snapshotID != nil else {
                isInputFocused = false
                return
            }

            Task { @MainActor in
                await Task.yield()
                guard viewModel.selectedSnapshot?.snapshotID == snapshotID else { return }
                isInputFocused = true
            }
        }
        .onDisappear {
            viewModel.cancelRequest()
        }
    }
}

private extension ChatbotView {
    var background: some View {
        LinearGradient(
            stops: [
                .init(color: Color(hex: 0xD3E5F7), location: 0),
                .init(color: Color(hex: 0xF7F7F7), location: 0.54),
                .init(color: Color(hex: 0xF7F7F7), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    var closeToolbar: some View {
        HStack {
            Button {
                isInputFocused = false
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.black)
                    .frame(width: 50, height: 50)
                    .background(.white.opacity(0.55), in: Circle())
                    .overlay {
                        Circle()
                            .stroke(.white.opacity(0.9), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.08), radius: 12, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chatbot-close-button")
            .accessibilityLabel("챗봇 닫기")

            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.top, 11)
        .frame(height: 70, alignment: .top)
    }

    var discoveryContent: some View {
        VStack(spacing: 0) {
            Text("AI Chat")
                .font(.pretendard(.semiBold, size: 14))
                .foregroundStyle(Color.appBlue)
                .padding(.horizontal, 17)
                .frame(height: 34)
                .background(Color.appBlue10, in: Capsule())
                .accessibilityIdentifier("chatbot-ai-badge")
                .padding(.top, 17)

            Text("맞춤 계곡 정보를\n찾아보세요")
                .font(.pretendard(.bold, size: 30))
                .lineSpacing(7)
                .multilineTextAlignment(.center)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.appBlue, Color(hex: 0x003665)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .accessibilityIdentifier("chatbot-welcome-title")
                .padding(.top, 16)

            if viewModel.selectedSnapshot == nil {
                valleySelectionCard
                    .padding(.horizontal, 22)
                    .padding(.top, 42)
                    .padding(.bottom, 10)
            } else {
                Spacer(minLength: 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var valleySelectionCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.appBlue)
                    .accessibilityHidden(true)

                Text("궁금한 계곡이 있나요?")
                    .font(.pretendard(.semiBold, size: 18))
                    .foregroundStyle(.black)
            }
            .padding(.bottom, 17)

            if viewModel.snapshots.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(Color.appBlue)
                    Text("계곡 안전 정보를 불러오고 있어요")
                        .font(.pretendard(.medium, size: 14))
                        .foregroundStyle(Color.appGray500)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.snapshots, id: \.snapshotID) { snapshot in
                            valleyRow(snapshot)
                        }
                    }
                }
                .accessibilityIdentifier("chatbot-valley-list")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: 448)
        .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    func valleyRow(_ snapshot: RiskSnapshot) -> some View {
        Button {
            viewModel.selectValley(snapshot)
        } label: {
            HStack(spacing: 10) {
                Text(snapshot.valley.name)
                    .font(.pretendard(.semiBold, size: 16))
                    .foregroundStyle(Color.appGray700)
                    .lineLimit(1)

                Text(regionLabel(for: snapshot))
                    .font(.pretendard(.medium, size: 13))
                    .foregroundStyle(Color.appGray500)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.appGray400)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 13)
            .frame(maxWidth: .infinity, minHeight: 45)
            .background(Color(hex: 0xF7F7F7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chatbot-valley-\(snapshot.valley.id)")
        .accessibilityLabel("\(snapshot.valley.name), \(regionLabel(for: snapshot))")
        .accessibilityHint("선택하면 입력창에서 이 계곡에 대해 질문할 수 있습니다")
    }

    func regionLabel(for snapshot: RiskSnapshot) -> String {
        valleyRegionLabels[snapshot.valley.name] ?? "경상북도"
    }

    var messagesContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    ForEach(viewModel.messages) { message in
                        ChatbotMessageRow(message: message)
                            .id(message.id)
                    }

                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage)
                            .font(.pretendard(.medium, size: 13))
                            .foregroundStyle(Color.appRed)
                            .padding(.horizontal, 24)
                    }

                    Color.clear
                        .frame(height: 24)
                        .id(Self.messageListBottomID)
                }
                .padding(.top, 28)
            }
            .accessibilityIdentifier("chatbot-message-list")
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: viewModel.messages.count) { _, _ in
                scrollToLatest(using: proxy, animated: true)
            }
            .onChange(of: viewModel.messages.last?.text) { _, _ in
                scrollToLatest(using: proxy, animated: false)
            }
            .onChange(of: viewModel.errorMessage) { _, _ in
                scrollToLatest(using: proxy, animated: false)
            }
        }
    }

    func scrollToLatest(using proxy: ScrollViewProxy, animated: Bool) {
        Task { @MainActor in
            await Task.yield()

            if animated {
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(Self.messageListBottomID, anchor: .bottom)
                }
            } else {
                proxy.scrollTo(Self.messageListBottomID, anchor: .bottom)
            }
        }
    }

    var composer: some View {
        HStack(spacing: 10) {
            if let valleyName = viewModel.selectedValleyName {
                Button {
                    isInputFocused = false
                    viewModel.reset()
                } label: {
                    HStack(spacing: 7) {
                        Text(valleyName)
                            .font(.pretendard(.semiBold, size: 15))
                            .lineLimit(1)

                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(Color.appBlue)
                    .padding(.horizontal, 13)
                    .frame(height: 34)
                    .background(Color.appBlue10, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chatbot-selected-valley-chip")
                .accessibilityLabel("선택된 계곡 \(valleyName), 선택 해제")
                .accessibilityHint("두 번 탭하면 계곡 선택을 해제합니다")
            }

            TextField(composerPlaceholder, text: $viewModel.inputText)
                .font(.pretendard(.medium, size: 16))
                .foregroundStyle(.black)
                .lineLimit(1)
                .focused($isInputFocused)
                .submitLabel(.send)
                .onSubmit(sendMessage)
.disabled(!viewModel.isSelectedValleyDetailAvailable || viewModel.isRequesting)
                .accessibilityIdentifier("chatbot-input-field")

            if viewModel.canSend {
                Button(action: sendMessage) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 40)
                        .background(Color.appBlue, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chatbot-send-button")
                .accessibilityLabel("질문 보내기")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.leading, viewModel.selectedSnapshot == nil ? 18 : 7)
        .padding(.trailing, 7)
        .padding(.vertical, 6)
        .frame(height: 52)
        .background(composerBackground, in: Capsule())
        .overlay {
            if viewModel.selectedSnapshot != nil {
                Capsule()
                    .stroke(Color.appBlue, lineWidth: 2)
            }
        }
        .shadow(
            color: viewModel.selectedSnapshot == nil ? .clear : Color.appBlue.opacity(0.14),
            radius: 14,
            y: 5
        )
        .padding(.horizontal, 22)
        .padding(.top, 10)
        .padding(.bottom, 11)
        .animation(.easeOut(duration: 0.18), value: viewModel.canSend)
    }

    var composerPlaceholder: String {
        if viewModel.snapshots.isEmpty {
            return "계곡 정보를 불러오는 중이에요"
        }
        if viewModel.selectedSnapshot == nil {
            return "먼저 계곡을 선택해 주세요"
        }
        if !viewModel.isSelectedValleyDetailAvailable {
            return "계곡 상세 정보를 불러오는 중이에요"
        }
        return "에 대해 물어보세요"
    }

    var composerBackground: Color {
        viewModel.selectedSnapshot == nil ? Color(hex: 0xECECEC) : .white
    }

    func sendMessage() {
        guard viewModel.canSend else { return }
        viewModel.sendMessage()
    }
}

private struct ChatbotMessageRow: View {
    let message: ChatbotMessage

    var body: some View {
        if message.role == .user {
            HStack {
                Spacer(minLength: 24)

                Group {
                    if let valley = message.valleyContext {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .center, spacing: 10) {
                                valleyChip(name: valley.name, allowsWrapping: false)

                                userQuestion(lineLimit: 1)
                            }

                            VStack(alignment: .leading, spacing: 10) {
                                valleyChip(name: valley.name, allowsWrapping: true)
                                userQuestion()
                            }
                        }
                    } else {
                        userQuestion()
                    }
                }
                .padding(.horizontal, 17)
                .padding(.vertical, 14)
                .background(.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(userMessageAccessibilityLabel)
            }
            .padding(.horizontal, 24)
        } else {
            VStack(alignment: .leading, spacing: 20) {
                assistantMark

                if message.text.isEmpty && message.isStreaming {
                    HStack(spacing: 9) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Color.appBlue)
                        Text("답변을 준비하고 있어요")
                            .font(.pretendard(.medium, size: 15))
                            .foregroundStyle(Color.appGray500)
                    }
                } else {
                    Text(message.text)
                        .font(.pretendard(.medium, size: 16))
                        .foregroundStyle(.black)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(message.isStreaming ? "답변 생성 중, \(message.text)" : message.text)
        }
    }

    private var userMessageAccessibilityLabel: String {
        guard let valley = message.valleyContext else { return message.text }
        return "선택한 계곡 \(valley.name). 질문: \(message.text)"
    }

    private func valleyChip(name: String, allowsWrapping: Bool) -> some View {
        Text(name)
            .font(.pretendard(.semiBold, size: 15))
            .foregroundStyle(Color.appBlue)
            .lineLimit(allowsWrapping ? 2 : 1)
            .fixedSize(horizontal: !allowsWrapping, vertical: true)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(Color.appBlue10, in: Capsule())
            .accessibilityIdentifier("chatbot-user-message-valley-chip")
    }

    private func userQuestion(lineLimit: Int? = nil) -> some View {
        Text(message.text)
            .font(.pretendard(.medium, size: 16))
            .foregroundStyle(.black)
            .lineSpacing(4)
            .lineLimit(lineLimit)
            .fixedSize(horizontal: lineLimit != nil, vertical: true)
            .textSelection(.enabled)
    }

    private var assistantMark: some View {
        ZStack {
            Image(systemName: "seal.fill")
                .font(.system(size: 34))
                .foregroundStyle(Color.appBlue)

            HStack(spacing: 3) {
                Capsule()
                    .fill(.white)
                    .frame(width: 4, height: 13)
                Capsule()
                    .fill(.white)
                    .frame(width: 4, height: 13)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct ChatbotViewPreview: PreviewProvider {
    static var previews: some View {
        Text("ChatbotView는 RiskSnapshot 목록과 계곡 상세 원문을 주입해 미리 봅니다.")
    }
}
