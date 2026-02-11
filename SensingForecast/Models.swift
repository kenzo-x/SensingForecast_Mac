import Foundation

struct Article: Identifiable, Hashable {
    let id: Int
    let title: String
    let org: String
    let source: String
    let url: String
    let date: Date
    let summary: String
    let industry: String?
    let keywords: [String]
}

struct WeeklyBundle {
    let key: String
    let start: Date
    let end: Date
    let articles: [Article]
}

struct KeywordFilterState: Hashable {
    var keyword: String = ""
    var keywordAnd: [String] = []
    var keywordOr: [String] = []

    var hasAny: Bool {
        !keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !keywordAnd.isEmpty || !keywordOr.isEmpty
    }

    var label: String {
        var parts: [String] = []
        if !keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append(keyword)
        }
        if !keywordAnd.isEmpty {
            parts.append("AND(\(keywordAnd.joined(separator: "・")))")
        }
        if !keywordOr.isEmpty {
            parts.append("OR(\(keywordOr.joined(separator: "・")))")
        }
        return parts.joined(separator: "＋")
    }
}

struct OrgOption: Identifiable, Hashable {
    let id: String
    let name: String
    let count: Int
}

struct CountedOption: Identifiable, Hashable {
    let id: String
    let name: String
    let count: Int
}
