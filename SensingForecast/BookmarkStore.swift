import Foundation

actor BookmarkStore {
    static let shared = BookmarkStore()

    func loadBookmarks(for weekKey: String) -> Set<String> {
        let path = bookmarkPath(for: weekKey)
        guard let data = try? Data(contentsOf: path) else { return [] }
        do {
            let decoded = try JSONDecoder().decode(BookmarkPayload.self, from: data)
            return Set(decoded.urls)
        } catch {
            return []
        }
    }

    func saveBookmarks(_ urls: Set<String>, for weekKey: String) {
        let path = bookmarkPath(for: weekKey)
        let payload = BookmarkPayload(urls: Array(urls).sorted())
        do {
            let data = try JSONEncoder().encode(payload)
            try FileManager.default.createDirectory(at: ArticlePaths.bookmarkDirectory, withIntermediateDirectories: true)
            try data.write(to: path)
        } catch {
            return
        }
    }

    func toggle(url: String, weekKey: String, isBookmarked: Bool) -> Set<String> {
        var current = loadBookmarks(for: weekKey)
        if isBookmarked {
            current.insert(url)
        } else {
            current.remove(url)
        }
        saveBookmarks(current, for: weekKey)
        return current
    }

    private func bookmarkPath(for weekKey: String) -> URL {
        ArticlePaths.bookmarkDirectory.appendingPathComponent("bookmarks_\(weekKey).json")
    }

    private struct BookmarkPayload: Codable {
        let urls: [String]
    }
}
