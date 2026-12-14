import SwiftUI
import PortMasterCore
import PortMasterNet

public struct PortMasterApp: App {
    @StateObject private var store = SessionStore()
    @StateObject private var connections = ConnectionManager()

    public init() {
        _store = StateObject(wrappedValue: SessionStore())
        _connections = StateObject(wrappedValue: ConnectionManager())
        AppTheme.apply(settings: _store.wrappedValue.settings)
    }

    public var body: some Scene {
        WindowGroup {
            MainWindowView(store: store, connections: connections)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1360, height: 860)
        .commands { MainMenuCommands() }
    }

    public init(store: SessionStore, connections: ConnectionManager) {
        AppTheme.apply(settings: store.settings)
        _store = StateObject(wrappedValue: store)
        _connections = StateObject(wrappedValue: connections)
    }
}
