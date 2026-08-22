//
//  WaterLevelGaugeView.swift
//  ValleyRisk
//

import SwiftUI

/// 지역 평균 수위를 나타내는 세로 게이지입니다. 아래에 말풍선형 변화량 칩이 붙습니다.
struct WaterLevelGaugeView: View {
    /// 0...1, 게이지에서 파란색으로 채울 비율
    let fillRatio: CGFloat
    let deltaText: String

    /// 등장 시 0에서 목표까지 차오르는 애니메이션에 씁니다.
    @State private var animatedRatio: CGFloat = 0

    var body: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.appGray200)
                .frame(width: 80, height: 117)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color.appBlue)
                        .frame(height: 117 * min(max(animatedRatio, 0), 1))
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            deltaBubble
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.2)) {
                animatedRatio = fillRatio
            }
        }
        .onChange(of: fillRatio) { _, newRatio in
            withAnimation(.easeInOut(duration: 0.8)) {
                animatedRatio = newRatio
            }
        }
    }

    /// 위쪽으로 봉긋한 꼬리가 달린 말풍선 칩입니다.
    private var deltaBubble: some View {
        VStack(spacing: 0) {
            BubbleTail()
                .fill(Color.appBlue10)
                .frame(width: 18, height: 7)

            Text(deltaText)
                .font(.pretendard(.semiBold, size: 14))
                .kerning(-0.35)
                .foregroundStyle(Color.appBlue)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Color.appBlue10, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}

private struct BubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control: CGPoint(x: rect.midX, y: rect.minY - rect.height)
        )
        path.closeSubpath()
        return path
    }
}

#Preview {
    WaterLevelGaugeView(fillRatio: 24 / 117, deltaText: "-0.01m")
        .padding()
        .background(Color.appBg)
}
