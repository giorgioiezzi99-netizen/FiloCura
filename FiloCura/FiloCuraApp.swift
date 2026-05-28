//
//  FiloCuraApp.swift
//  FiloCura
//
//  Created by Giorgio Iezzi on 2026-05-13.
//

import SwiftUI

@main
struct FiloCuraApp: App {
    @UIApplicationDelegateAdaptor(FiloNotificationAppDelegate.self) private var notificationDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.light)
        }
    }
}
