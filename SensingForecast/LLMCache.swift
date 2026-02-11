import Foundation

actor LLMCache {
    static let shared = LLMCache()

    func loadMarkdown(for key: String) -> String? {
        let url = ArticlePaths.weeklyCacheDirectory.appendingPathComponent("\(key).md")
        return try? String(contentsOf: url, encoding: .utf8)
    }

    func saveMarkdown(_ text: String, key: String) {
        let dir = ArticlePaths.weeklyCacheDirectory
        let url = dir.appendingPathComponent("\(key).md")
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            return
        }
    }
}

struct CacheKeyBuilder {
    static func build(
        weekKey: String,
        label: String,
        model: String,
        profile: String,
        industry: String,
        keywordLabel: String
    ) -> String {
        let safeLabel = Slugifier.safeSlug(label)
        let prof = profile.isEmpty ? "" : "_profile-\(Slugifier.safeSlug(profile))"
        let ind = industry.isEmpty ? "" : "_ind-\(Slugifier.safeSlug(industry))"
        let kw = keywordLabel.isEmpty ? "" : "_kw-\(Slugifier.safeSlug(keywordLabel))"
        return "\(weekKey)_\(safeLabel)_\(model)\(prof)\(ind)\(kw)"
    }
}
