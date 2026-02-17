//
//  translasionApp.swift
//  translasion
//
//  Created by sl g on 2026/2/17.
//

import SwiftUI
import AppKit

@main
struct translasionApp: App {
    var body: some Scene {
        MenuBarExtra("Translasion", systemImage: "globe") {
            VStack(spacing: 0) {
                ContentView(compactMode: true)

                Divider()

                HStack {
                    Spacer()
                    Button("退出") {
                        NSApplication.shared.terminate(nil)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
        .menuBarExtraStyle(.window)
    }
}
