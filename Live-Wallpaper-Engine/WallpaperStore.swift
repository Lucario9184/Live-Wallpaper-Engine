//
//  WallpaperStore.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import Foundation

enum WallpaperStore {
    private static let key = "wallpaperBookmark"

    static func save(_ url: URL) {
        guard let data = try? url.bookmarkData(options: .withSecurityScope,
                                               includingResourceValuesForKeys: nil,
                                               relativeTo: nil) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    /// Returns a URL with security-scoped access started. Call stopAccessing when done.
    static func load() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data,
                                 options: .withSecurityScope,
                                 relativeTo: nil,
                                 bookmarkDataIsStale: &stale) else { return nil }
        if stale { save(url) }
        _ = url.startAccessingSecurityScopedResource()
        return url
    }
}
