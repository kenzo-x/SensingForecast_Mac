import Foundation

enum FilterEngine {
    static func orgOptions(from articles: [Article], sortMode: OrgSortMode) -> [OrgOption] {
        var counts: [String: Int] = [:]
        for article in articles {
            let parts = article.org.split { ",、／/;".contains($0) }
            for part in parts {
                let name = part.trimmingCharacters(in: .whitespacesAndNewlines)
                if name.isEmpty { continue }
                if !isAlphabeticPrefix(name) { continue }
                counts[name, default: 0] += 1
            }
        }
        let items = counts.map { key, value in
            OrgOption(id: key, name: key, count: value)
        }
        switch sortMode {
        case .alpha:
            return items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .frequency:
            return items.sorted { ($0.count, $1.name) > ($1.count, $0.name) }
        }
    }

    static func industryOptions(from articles: [Article]) -> [CountedOption] {
        var counts: [String: Int] = [:]
        for article in articles {
            guard let industry = article.industry else { continue }
            let parts = industry.split { ",、／/;".contains($0) }
            for part in parts {
                let name = part.trimmingCharacters(in: .whitespacesAndNewlines)
                if name.isEmpty { continue }
                counts[name, default: 0] += 1
            }
        }
        let items = counts.map { CountedOption(id: $0.key, name: $0.key, count: $0.value) }
        return items.sorted { ($0.count, $0.name) > ($1.count, $1.name) }
    }

    static func keywordOptions(from articles: [Article]) -> [CountedOption] {
        var counts: [String: Int] = [:]
        for article in articles {
            for keyword in article.keywords {
                counts[keyword, default: 0] += 1
            }
        }
        let pinnedSet = Set(KeywordConstants.pinnedKeywords)
        let pinnedItems = KeywordConstants.pinnedKeywords.map { keyword in
            CountedOption(id: keyword, name: keyword, count: counts[keyword, default: 0])
        }
        let rest = counts.filter { !pinnedSet.contains($0.key) }
            .map { CountedOption(id: $0.key, name: $0.key, count: $0.value) }
            .sorted { ($0.count, $0.name) > ($1.count, $1.name) }
        return pinnedItems + rest
    }

    private static func isAlphabeticPrefix(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if let match = trimmed.range(of: "^[\\[(（【]\\s*([^\\])）】]+)\\s*[\\])）】]", options: .regularExpression) {
            let inner = String(trimmed[match]).replacingOccurrences(of: "[\\[(（【]|[\\])）】]", with: "", options: .regularExpression)
            return inner.first?.isASCII == true && inner.first?.isLetter == true
        }
        if let prefix = trimmed.split(whereSeparator: { " :：_-・–—−".contains($0) }).first {
            return prefix.first?.isASCII == true && prefix.first?.isLetter == true
        }
        return false
    }

    static func applyFilters(
        articles: [Article],
        selectedOrg: String,
        selectedIndustry: String,
        keywordState: KeywordFilterState,
        bookmarkOnly: Bool,
        bookmarkedUrls: Set<String>
    ) -> [Article] {
        var filtered = articles

        if bookmarkOnly {
            filtered = filtered.filter { bookmarkedUrls.contains($0.url) }
        }

        let orgTrimmed = selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines)
        if !orgTrimmed.isEmpty {
            filtered = filtered.filter { $0.org.localizedCaseInsensitiveContains(orgTrimmed) }
        }

        let industryTrimmed = selectedIndustry.trimmingCharacters(in: .whitespacesAndNewlines)
        if !industryTrimmed.isEmpty {
            filtered = filtered.filter { $0.industry?.localizedCaseInsensitiveContains(industryTrimmed) == true }
        }

        if keywordState.hasAny {
            filtered = filtered.filter { article in
                let keywordField = article.keywords.joined(separator: " ")
                if !keywordState.keyword.isEmpty {
                    if !keywordField.localizedCaseInsensitiveContains(keywordState.keyword) { return false }
                }
                for term in keywordState.keywordAnd {
                    if !keywordField.localizedCaseInsensitiveContains(term) { return false }
                }
                if !keywordState.keywordOr.isEmpty {
                    var matches = false
                    for term in keywordState.keywordOr {
                        if keywordField.localizedCaseInsensitiveContains(term) {
                            matches = true
                            break
                        }
                    }
                    if !matches { return false }
                }
                return true
            }
        }

        return filtered.sorted { $0.date > $1.date }
    }
}

enum OrgSortMode: String, CaseIterable {
    case frequency
    case alpha

    var label: String {
        switch self {
        case .frequency: return "頻度"
        case .alpha: return "あいうえお"
        }
    }
}
