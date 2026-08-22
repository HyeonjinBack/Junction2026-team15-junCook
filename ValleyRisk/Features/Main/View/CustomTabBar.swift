//
//  CustomTabBar.swift
//  ValleyRisk
//

import SwiftUI

/// Figma(235:4351) 탭바를 Liquid Glass 재질로 그대로 그린 커스텀 바입니다.
///
/// - 탭 버튼은 `contentShape`로 캡슐 전체가 터치 영역입니다. (투명 영역 터치 통과 방지)
/// - `interactive()` 글래스가 방울 누르는 반응을, `matchedGeometryEffect`가
///   선택 캡슐이 늘어나며 미끄러지는 전환을 만듭니다.
struct CustomTabBar: View {
    @Binding var selectedTab: AppTab
    let onChatTap: () -> Void

    @Namespace private var selectionNamespace

    var body: some View {
        GlassEffectContainer(spacing: 20) {
            HStack {
                HStack(spacing: 0) {
                    tabItem(.dashboard, icon: "house.fill", label: "홈")
                    tabItem(.search, icon: "water.waves", label: "검색")
                }
                .padding(6)
                .glassEffect(.regular.interactive(), in: Capsule())

                Spacer(minLength: 16)

                Button(action: onChatTap) {
                    Image(systemName: "ellipsis.message.fill")
                        .font(.system(size: 25, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(Color.appBlue.opacity(0.72)).interactive(), in: Circle())
                .accessibilityLabel("챗봇")
                .accessibilityIdentifier("chatbot-floating-button")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 22)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private func tabItem(_ tab: AppTab, icon: String, label: String) -> some View {
        let isSelected = selectedTab == tab

        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))

                Text(label)
                    .font(.pretendard(.semiBold, size: 11))
            }
            .foregroundStyle(isSelected ? Color.appBlue : .black)
            .frame(width: 116, height: 52)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .background {
            if isSelected {
                // 선택 표시는 글래스 렌즈로 그리고, glassEffectID로 탭 사이를
                // 물방울처럼 늘어나며 이동하는 모핑을 만듭니다.
                Capsule()
                    .fill(.clear)
                    .glassEffect(.regular.tint(.white.opacity(0.5)), in: Capsule())
                    .glassEffectID("selection", in: selectionNamespace)
                    .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
                    .matchedGeometryEffect(id: "selection", in: selectionNamespace)
            }
        }
    }
}

#Preview {
    @Previewable @State var tab = AppTab.dashboard
    return ZStack(alignment: .bottom) {
        Color.appBg.ignoresSafeArea()
        CustomTabBar(selectedTab: $tab, onChatTap: {})
    }
}
