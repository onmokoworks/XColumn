import SwiftUI

@main
struct XColumnMacApp: App {
    @StateObject private var store = ColumnStore()

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store).frame(minWidth: 720, minHeight: 560)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Add column") { store.addColumn() }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
            }
        }
    }
}
