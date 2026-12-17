import SwiftUI

/// Defines the menu bar scene for the wallpaper app.
@main
struct MyApp: App {
    // MARK: - Scene

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Wallpaper", systemImage: "photo") {
            MenuContent(delegate: appDelegate)
        }
    }
}

/// Displays wallpaper selection and the app's menu bar controls.
struct MenuContent: View {
    // MARK: - Menu content

    @ObservedObject var delegate: AppDelegate

    var body: some View {
        ForEach(delegate.library.items) { item in
            // Toggle renders the selected checkmark correctly in a MenuBarExtra menu.
            Toggle(item.name, isOn: Binding(
                get: { delegate.library.activeID == item.id },
                set: { _ in delegate.activate(item) }
            ))
        }

        if !delegate.library.items.isEmpty {
            Menu("Remove") {
                ForEach(delegate.library.items.filter { $0.kind != .metal }) { item in
                    Button(item.name) { delegate.remove(item) }
                }
            }
        }
        Menu("Rotate Wallpapers") {
            ForEach([0, 5, 15, 30, 60], id: \.self) { minutes in
                Toggle(minutes == 0 ? "Off" : "Every \(minutes) min",
                       isOn: Binding(
                           get: { delegate.rotationMinutes == minutes },
                           set: { _ in delegate.rotationMinutes = minutes }
                       ))
            }
        }

        Divider()
        Button("Add Video…") { delegate.addVideo() }
        Button("Add Web Folder…") { delegate.addWebFolder() }
        Divider()
        Menu("Frame Rate") {
            ForEach([0, 15, 30, 60], id: \.self) { fps in
                Toggle(fps == 0 ? "Auto" : "\(fps) fps",
                       isOn: Binding(
                           get: { delegate.frameRateCap == fps },
                           set: { _ in delegate.frameRateCap = fps }
                       ))
            }
        }
        Toggle("Pause on Battery", isOn: Binding(
            get: { delegate.pauseOnBattery },
            set: { delegate.pauseOnBattery = $0 }
        ))
        Toggle("Launch at Login", isOn: Binding(
            get: { delegate.launchAtLogin },
            set: { delegate.launchAtLogin = $0 }
        ))
        Divider()
        Button("Quit") { NSApplication.shared.terminate(nil) }
    }
}
