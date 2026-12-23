import SwiftUI
import UserNotifications

@main
struct LaboratorioApp: App {
    @StateObject private var store = LabStore()

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            HomeView().environmentObject(store)
        }
    }
}
