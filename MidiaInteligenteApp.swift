import SwiftUI

@main
struct MidiaInteligenteApp: App {
    @StateObject private var store = RecordStore()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(store)
        }
    }
}
