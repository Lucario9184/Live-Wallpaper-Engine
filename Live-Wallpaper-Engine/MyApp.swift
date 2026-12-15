import SwiftUI

@main
struct MyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Wallpaper", systemImage: "photo") {
            Button("Video Wallpaper") { appDelegate.mode = .video; appDelegate.rebuild() }
            Button("Web Wallpaper (demo)") { appDelegate.mode = .web; appDelegate.rebuild() }
            Button("Shader Wallpaper (Metal)") { appDelegate.mode = .metal; appDelegate.rebuild() }
            Divider()
            Button("Choose Video…") { appDelegate.mode = .video; appDelegate.chooseVideo() }
            Divider()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
    }
}
