import Foundation

struct WallpaperItem: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case video, web, metal }

    let id: UUID
    var name: String
    var kind: Kind
    var bookmark: Data?        // nil for built-ins like the Metal shader
    var fileName: String? = nil      // add this: name of the copied video file

}

final class WallpaperLibrary {
    private let itemsKey = "libraryItems"
    private let activeKey = "libraryActiveID"

    private(set) var items: [WallpaperItem] = []
    var activeID: UUID? {
        get { UserDefaults.standard.string(forKey: activeKey).flatMap(UUID.init) }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: activeKey) }
    }

    init() {
        load()
        if !items.contains(where: { $0.kind == .metal }) {
            items.append(WallpaperItem(id: UUID(), name: "Shader (Metal)", kind: .metal, bookmark: nil))
            save()
        }
    }

    var active: WallpaperItem? { items.first { $0.id == activeID } }

    @discardableResult
    func add(url: URL, kind: WallpaperItem.Kind) -> WallpaperItem? {
        guard let data = try? url.bookmarkData(options: .withSecurityScope,
                                               includingResourceValuesForKeys: nil,
                                               relativeTo: nil) else { return nil }
        let name = url.deletingPathExtension().lastPathComponent
        let item = WallpaperItem(id: UUID(), name: name, kind: kind, bookmark: data)
        items.append(item)
        save()
        return item
    }

    func remove(_ item: WallpaperItem) {
        if let name = item.fileName {
            try? FileManager.default.removeItem(at: Self.videosDirectory.appendingPathComponent(name))
        }
        items.removeAll { $0 == item }
        if activeID == item.id { activeID = nil }
        save()
    }

    /// Resolves an item's bookmark and starts security-scoped access.
    func resolve(_ item: WallpaperItem) -> URL? {
        if let name = item.fileName {
            return Self.videosDirectory.appendingPathComponent(name)
        }
        guard let data = item.bookmark else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data,
                                 options: .withSecurityScope,
                                 relativeTo: nil,
                                 bookmarkDataIsStale: &stale) else { return nil }
        if stale, let fresh = try? url.bookmarkData(options: .withSecurityScope,
                                                    includingResourceValuesForKeys: nil,
                                                    relativeTo: nil),
           let i = items.firstIndex(of: item) {
            items[i].bookmark = fresh
            save()
        }
        _ = url.startAccessingSecurityScopedResource()
        return url
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: itemsKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: itemsKey),
              let decoded = try? JSONDecoder().decode([WallpaperItem].self, from: data) else { return }
        items = decoded
    }
    static var videosDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Wallpapers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @discardableResult
    func importVideo(from url: URL) -> WallpaperItem? {
        let id = UUID()
        let fileName = "\(id.uuidString).\(url.pathExtension)"
        let dest = Self.videosDirectory.appendingPathComponent(fileName)
        do {
            try FileManager.default.copyItem(at: url, to: dest)
        } catch {
            print("VIDEO: import failed:", error)
            return nil
        }
        let name = url.deletingPathExtension().lastPathComponent
        let item = WallpaperItem(id: id, name: name, kind: .video, bookmark: nil, fileName: fileName)
        items.append(item)
        save()
        return item
    }
}
