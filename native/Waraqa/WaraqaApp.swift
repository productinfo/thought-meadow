import SwiftUI

// Name the property-wrapper type explicitly for compatibility across SDKs.
typealias ViewState<Value> = State<Value>

@main struct WaraqaApp: App {
    @UIApplicationDelegateAdaptor(MeadowAppDelegate.self) private var delegate
    @StateObject private var store = NotebookStore()
    @StateObject private var subscription = PlusSubscription()
    @StateObject private var invitations = CloudShareInbox.shared
    @Environment(\.scenePhase) private var phase
    @AppStorage("appLanguage") private var language = "system"
    var body: some Scene {
        WindowGroup {
            WaraqaRoot(language: language)
                .environmentObject(store)
                .environmentObject(subscription)
                .environmentObject(invitations)
                .environment(\.layoutDirection, AppLanguage.isArabic ? .rightToLeft : .leftToRight)
                .environment(\.locale, AppLanguage.locale)
                .tint(.waraqaGreen)
                .task { await subscription.watch() }
                .task(id: phase) {
                    if phase == .active { await subscription.refresh() }
                }
        }
    }
}
extension Color {
    static let waraqaGreen = Color(red:0.19,green:0.36,blue:0.28)
    static let waraqaCream = Color(uiColor:.systemGroupedBackground)
}
