import SwiftUI

@main
struct MyTVRemoteApp: App {
    @StateObject private var ble = BLEManager()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(ble).preferredColorScheme(.dark)
        }
    }
}
