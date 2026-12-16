import SwiftUI

@main
struct MyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Wallpaper", systemImage: "photo") {
            MenuContent(delegate: appDelegate)
        }
    }
}

struct MenuContent: View {
    @ObservedObject var delegate: AppDelegate

    var body: some View {
        ForEach(delegate.library.items) { item in
            Button {
                delegate.activate(item)
            } label: {
                if item.id == delegate.library.activeID {
                    Label(item.name, systemImage: "checkmark")
                } else {
                    Text(item.name)
                }
            }
        }

        if !delegate.library.items.isEmpty {
            Menu("Remove") {
                ForEach(delegate.library.items.filter { $0.kind != .metal }) { item in
                    Button(item.name) { delegate.remove(item) }
                }
            }
        }

        Divider()
        Button("Add Video…") { delegate.addVideo() }
        Button("Add Web Folder…") { delegate.addWebFolder() }
        Divider()
        Toggle("Launch at Login", isOn: Binding(
            get: { delegate.launchAtLogin },
            set: { delegate.launchAtLogin = $0 }
        ))
        Divider()
        Button("Quit") { NSApplication.shared.terminate(nil) }
    }
}
