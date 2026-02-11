//
//  SensingForecastApp.swift
//  SensingForecast
//
//  Created by Kenzo Mine on 2026/02/10.
//

import SwiftUI
import AppKit

@main
struct SensingForecastApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .commands {
            CommandGroup(after: .importExport) {
                Button("Select Source Folder…") {
                    openSourceFolderPicker()
                }
                .keyboardShortcut("O", modifiers: [.command, .shift])
            }
        }
    }

    private func openSourceFolderPicker() {
        let panel = NSOpenPanel()
        panel.title = "Select Source Folder"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            UserDefaults.standard.set(url.path, forKey: AppConstants.articleBasePathKey)
            NotificationCenter.default.post(name: .sourcePathChanged, object: url.path)
        }
    }
}
