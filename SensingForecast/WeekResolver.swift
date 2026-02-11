import Foundation

enum WeekResolver {
    static func weekKeyAndRange(from input: String) -> (key: String, start: Date, end: Date) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased() == "latest" {
            if let latestStart = resolveLatestWeekFromFiles() {
                let end = Calendar.current.date(byAdding: .day, value: 6, to: latestStart) ?? latestStart
                return (key: dateKey(latestStart), start: latestStart, end: end)
            }
            let fallback = sundayForDate(Date())
            let end = Calendar.current.date(byAdding: .day, value: 6, to: fallback) ?? fallback
            return (key: dateKey(fallback), start: fallback, end: end)
        }
        let date = parseDate(trimmed) ?? Date()
        let start = sundayForDate(date)
        let end = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start
        return (key: dateKey(start), start: start, end: end)
    }

    static func sundayForDate(_ date: Date) -> Date {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: date)
        let daysFromSunday = (weekday == 1) ? 0 : (weekday - 1)
        return cal.date(byAdding: .day, value: -daysFromSunday, to: cal.startOfDay(for: date)) ?? date
    }

    static func dateKey(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.calendar = Calendar.current
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: date)
    }

    static func parseDate(_ string: String) -> Date? {
        let fmts = ["yyyy-MM-dd", "yyyy/MM/dd", "yyyyMMdd"]
        for f in fmts {
            let fmt = DateFormatter()
            fmt.calendar = Calendar.current
            fmt.locale = Locale(identifier: "en_US_POSIX")
            fmt.dateFormat = f
            if let d = fmt.date(from: string) {
                return d
            }
        }
        return nil
    }

    static func resolveLatestWeekFromFiles(basePath: String = ArticlePaths.basePath) -> Date? {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: basePath) else {
            return nil
        }
        var latestEnd: Date?
        var latestStart: Date?
        let fmt = DateFormatter()
        fmt.calendar = Calendar.current
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyMMdd"

        for name in items where name.hasPrefix(AppConstants.weeklyFilePrefix) && name.hasSuffix(".xlsx") {
            let parts = name.split(separator: "_")
            guard parts.count >= 3 else { continue }
            let yy = String(parts[1])
            let mmdd = String(parts[2])
            let key = "\(yy)\(mmdd)"
            if let end = fmt.date(from: key) {
                let start = Calendar.current.date(byAdding: .day, value: -6, to: end) ?? end
                if latestEnd == nil || end > latestEnd! {
                    latestEnd = end
                    latestStart = start
                }
            }
        }
        return latestStart
    }
}

enum ArticlePaths {
    static var basePath: String {
        if let stored = UserDefaults.standard.string(forKey: AppConstants.articleBasePathKey), !stored.isEmpty {
            return stored
        }
        return ProcessInfo.processInfo.environment["ARTICLE_BASE_PATH"] ?? AppConstants.defaultArticleBasePath
    }

    static var bookmarkDirectory: URL {
        URL(fileURLWithPath: basePath).appendingPathComponent(AppConstants.bookmarksDirectoryName)
    }

    static var weeklyCacheDirectory: URL {
        URL(fileURLWithPath: basePath).appendingPathComponent(AppConstants.weeklyCacheDirectoryName)
    }
}

enum Slugifier {
    private static let forbidden = CharacterSet(charactersIn: "\\/:*?\"<>|\r\n\t")

    static func safeSlug(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let replaced = trimmed.unicodeScalars.map { scalar -> String in
            if forbidden.contains(scalar) {
                return "_"
            }
            return String(scalar)
        }.joined()
        let collapsed = replaced.replacingOccurrences(of: "_+", with: "_", options: .regularExpression)
        let final = collapsed.trimmingCharacters(in: CharacterSet(charactersIn: " ._"))
        if final.isEmpty {
            return "_"
        }
        if final.count > 100 {
            let idx = final.index(final.startIndex, offsetBy: 100)
            return String(final[..<idx])
        }
        return final
    }
}
