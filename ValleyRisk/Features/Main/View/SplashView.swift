//
//  SplashView.swift
//  ValleyRisk
//

import SwiftUI

/// 앱 시작 스플래시입니다. 로고가 떠 있다가 시간이 되면 바로 홈으로 전환됩니다.
///
/// 순서: 로고 등장(부드러운 스프링) → 잔잔한 흔들림 → 홈 표시. 약 2.2초이며,
/// 그동안 뒤에서는 요약 API 수집이 병렬로 진행됩니다.
struct SplashView: View {
    /// 스플래시가 끝나면 호출됩니다.
    let onFinished: () -> Void

    @State private var scale: CGFloat = 0.6
    @State private var opacity: Double = 0
    /// 물에 떠 있는 듯한 위아래 흔들림입니다.
    @State private var isBobbing = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [.white, .appBg], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image("DashboardLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .offset(y: isBobbing ? -4 : 4)
                    .shadow(color: Color.appBlue.opacity(0.25), radius: 24, y: 12)

                Text("Threshold")
                    .font(.pretendard(.bold, size: 24))
                    .kerning(-0.6)
                    .foregroundStyle(.black)
            }
            .scaleEffect(scale)
            .opacity(opacity)
        }
        .onAppear {
            // 1) 등장: 부드럽게 떠오릅니다.
            withAnimation(.spring(response: 0.8, dampingFraction: 0.8)) {
                scale = 1.0
                opacity = 1
            }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                isBobbing = true
            }

            // 2) 시간이 되면 바로 홈으로 전환합니다.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                onFinished()
            }
        }
    }
}

#Preview {
    SplashView(onFinished: {})
}
