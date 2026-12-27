import SwiftUI

@main
struct MuseMultiApp: App {
    @StateObject private var store = AccountStore()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
        }
    }
}
