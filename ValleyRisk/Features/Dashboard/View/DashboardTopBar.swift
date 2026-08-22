//
//  DashboardTopBar.swift
//  ValleyRisk
//

import SwiftUI

/// 대시보드 상단 로고/설정 바입니다.
struct DashboardTopBar: View {
    let onSettingsTap: () -> Void

    var body: some View {
        HStack {
            Image("DashboardLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)

            Spacer()

            Button(action: onSettingsTap) {
                Image(systemName: "gearshape")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(Color.appGray500)
            }
        }
    }
}

#Preview {
    DashboardTopBar(onSettingsTap: {})
        .padding()
        .background(Color.appBg)
}
