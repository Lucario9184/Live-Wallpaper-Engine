import Foundation

/// A saved wallpaper entry with the data needed to resolve its source.
struct WallpaperItem: Codable, Identifiable, Equatable {
    /// The supported wallpaper renderer.
    enum Kind: String, Codable {
        case video
        case web
        case metal
    }

    let id: UUID
    var name: String
    var kind: Kind
    var bookmark: Data?
    var fileName: String? = nil
}

/// Loads, persists, and resolves the user's wallpaper library.
final class WallpaperLibrary {
    // MARK: - Storage

    private let itemsKey = "libraryItems"
    private let activeKey = "libraryActiveID"

    private(set) var items: [WallpaperItem] = []

    /// The selected item's ID, stored separately so it remains stable across launches.
    var activeID: UUID? {
        get { UserDefaults.standard.string(forKey: activeKey).flatMap(UUID.init) }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: activeKey) }
    }

    /// Loads saved entries and ensures the built-in Metal wallpaper is available.
    init() {
        load()
        if !items.contains(where: { $0.kind == .metal }) {
            items.append(WallpaperItem(id: UUID(), name: "Shader (Metal)", kind: .metal, bookmark: nil))
            save()
        }
    }

    /// The saved item matching the active ID, if one exists.
    var active: WallpaperItem? { items.first { $0.id == activeID } }

    // MARK: - Library actions

    /// Adds a bookmark-backed item for a video or web folder.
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

    /// Removes an item and deletes its copied video file, if it has one.
    func remove(_ item: WallpaperItem) {
        if let name = item.fileName {
            try? FileManager.default.removeItem(at: Self.videosDirectory.appendingPathComponent(name))
        }
        items.removeAll { $0 == item }
        if activeID == item.id { activeID = nil }
        save()
    }

    /// Resolves an item's saved URL and starts security-scoped access when needed.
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

    // MARK: - Persistence

    /// Encodes the current entries using the existing saved-data key.
    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: itemsKey)
        }
    }

    /// Restores entries from the existing saved-data key when valid data exists.
    private func load() {
        guard let data = UserDefaults.standard.data(forKey: itemsKey),
              let decoded = try? JSONDecoder().decode([WallpaperItem].self, from: data) else { return }
        items = decoded
    }

    // MARK: - Video storage

    /// Returns the existing Application Support folder used for imported videos.
    static var videosDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Wallpapers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Copies a selected video into app storage and records its existing filename.
    ///
    /// AVPlayer cannot open a single-file security-scoped bookmark in this sandbox setup,
    /// so imported videos are copied into the app's Application Support folder.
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
