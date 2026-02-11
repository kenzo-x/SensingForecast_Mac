import Foundation

actor WeeklyDataStore {
    static let shared = WeeklyDataStore()

    private var cache: [String: WeeklyBundle] = [:]

    func loadWeek(weekLabel: String, forceReload: Bool = false) async throws -> WeeklyBundle {
        let (key, start, end) = WeekResolver.weekKeyAndRange(from: weekLabel)
        let isLatestLabel = weekLabel.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "latest"
        let latestKey = WeekResolver.resolveLatestWeekFromFiles().map { WeekResolver.dateKey($0) }
        let treatNoCache = isLatestLabel || (latestKey == key)

        if !forceReload && !treatNoCache, let cached = cache[key] {
            return cached
        }

        let bundle = try TimeLogger.measure("load-week-\(key)") {
            try loadWeekFromFiles(weekLabel: weekLabel, key: key, start: start, end: end)
        }
        if !treatNoCache {
            cache[key] = bundle
        }
        return bundle
    }

    private func loadWeekFromFiles(weekLabel: String, key: String, start: Date, end: Date) throws -> WeeklyBundle {
        let fileManager = FileManager.default
        let baseURL = URL(fileURLWithPath: ArticlePaths.basePath)
        let endKey = WeekResolver.dateKey(end)
        let endParts = endKey.split(separator: "-")
        guard endParts.count == 3 else { return WeeklyBundle(key: key, start: start, end: end, articles: []) }
        let yy = String(endParts[0].suffix(2))
        let mmdd = "\(endParts[1])\(endParts[2])"
        let patternPrefix = "\(AppConstants.weeklyFilePrefix)\(yy)_\(mmdd)_"

        let names = (try? fileManager.contentsOfDirectory(atPath: baseURL.path)) ?? []
        let targets = names.filter { $0.hasPrefix(patternPrefix) && $0.hasSuffix(".xlsx") }

        var articles: [Article] = []
        var index = 1
        for name in targets.sorted() {
            let fileURL = baseURL.appendingPathComponent(name)
            do {
                let rows = try ExcelReader.readRows(fileURL: fileURL)
                for row in rows {
                    let values = row.values
                    if let listValue = values[KeywordConstants.optionalListColumn], listValue != KeywordConstants.includeListValue {
                        continue
                    }

                    guard let title = values["タイトル"], !title.isEmpty,
                          let url = values["URL"], !url.isEmpty
                    else { continue }

                    let org = values["組織名"] ?? ""
                    let source = values["出典元"] ?? ""
                    let summary = values["Reserved1"] ?? ""
                    let industry = KeywordConstants.industryColumnCandidates.first { values[$0] != nil }.flatMap { values[$0] }
                    let keywordsRaw = KeywordConstants.keywordColumnCandidates.first { values[$0] != nil }.flatMap { values[$0] } ?? ""
                    let keywords = splitKeywords(keywordsRaw)

                    let dateString = values["日付"] ?? ""
                    if let date = parseExcelDate(dateString) {
                        if date < start || date > end { continue }
                        let article = Article(
                            id: index,
                            title: title,
                            org: org,
                            source: source,
                            url: url,
                            date: date,
                            summary: summary,
                            industry: industry,
                            keywords: keywords
                        )
                        articles.append(article)
                        index += 1
                    }
                }
            } catch {
                continue
            }
        }

        return WeeklyBundle(key: key, start: start, end: end, articles: articles)
    }

    private func parseExcelDate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if let direct = WeekResolver.parseDate(trimmed) {
            return direct
        }
        if let num = Double(trimmed) {
            return excelSerialDate(num)
        }
        return nil
    }

    private func excelSerialDate(_ serial: Double) -> Date? {
        // Excel serial date where 1 = 1899-12-31, but Excel treats 1900 as leap year.
        let base = DateComponents(calendar: Calendar.current, year: 1899, month: 12, day: 30)
        guard let baseDate = base.date else { return nil }
        return Calendar.current.date(byAdding: .day, value: Int(serial), to: baseDate)
    }

    private func splitKeywords(_ raw: String) -> [String] {
        let separators = CharacterSet(charactersIn: ",、，;；／/")
        return raw
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
