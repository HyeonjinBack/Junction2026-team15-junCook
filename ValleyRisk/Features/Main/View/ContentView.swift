//
//  ContentView.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import SwiftUI

struct ContentView: View {
    @State private var viewModel = ContentViewModel()

    var body: some View {
        VStack {
            Image(systemName: "globe")
                .imageScale(.large)
                .foregroundStyle(.tint)
            Text("Hello, world!")
        }
        .padding()
        .task {
            await viewModel.fetchGyeongbukValleys()
        }
    }
}

#Preview {
    ContentView()
}
