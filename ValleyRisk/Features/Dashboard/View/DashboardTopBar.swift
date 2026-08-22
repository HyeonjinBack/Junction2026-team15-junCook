//
//  DashboardTopBar.swift
//  ValleyRisk
//

import SwiftUI

/// 대시보드 상단 로고 바입니다.
struct DashboardTopBar: View {
    var body: some View {
        HStack {
            Image("DashboardLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 36, height: 36)

            Spacer()
        }
    }
}

#Preview {
    DashboardTopBar()
        .padding()
        .background(Color.appBg)
}
