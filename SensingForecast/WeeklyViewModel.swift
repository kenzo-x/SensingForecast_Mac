import Foundation
import SwiftUI
import Combine

@MainActor
final class WeeklyViewModel: ObservableObject {
    @Published var weeks: [String] = []
    @Published var selectedWeek: String = ""

    @Published var orgOptions: [OrgOption] = []
    @Published var industryOptions: [CountedOption] = []
    @Published var keywordOptions: [CountedOption] = []

    @Published var selectedOrg: String = ""
    @Published var selectedIndustry: String = ""
    @Published var selectedKeyword: String = ""
    @Published var keywordAnd: [String] = []
    @Published var keywordOr: [String] = []

    @Published var depMode: DependencyMode = .industryToKeyword
    @Published var orgSortMode: OrgSortMode = .frequency

    @Published var selectedModel: String = ModelCatalog.options.first?.id ?? "o4mini"
    @Published var selectedPrompt: String = ""
    @Published var regenerate: Bool = false
    @Published var bookmarkOnly: Bool = false

    @Published var analysisHTML: String = ""
    @Published var articles: [Article] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String = ""

    private var weekBundle: WeeklyBundle?
    private var bookmarkedUrls: Set<String> = []

    func bootstrap() {
        loadWeeks()
    }

    func loadWeeks() {
        let baseURL = URL(fileURLWithPath: ArticlePaths.basePath)
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(atPath: baseURL.path)) ?? []
        var set = Set<String>()
        for name in names where name.hasPrefix(AppConstants.weeklyFilePrefix) && name.hasSuffix(".xlsx") {
            let parts = name.split(separator: "_")
            guard parts.count >= 3 else { continue }
            let yy = String(parts[1])
            let mmdd = String(parts[2])
            let raw = "\(yy)\(mmdd)"
            let fmt = DateFormatter()
            fmt.calendar = Calendar.current
            fmt.locale = Locale(identifier: "en_US_POSIX")
            fmt.dateFormat = "yyMMdd"
            if let end = fmt.date(from: raw) {
                let start = Calendar.current.date(byAdding: .day, value: -6, to: end) ?? end
                set.insert(WeekResolver.dateKey(start))
            }
        }
        let sorted = set.sorted(by: >)
        weeks = ["latest"] + sorted
        if selectedWeek.isEmpty {
            selectedWeek = sorted.first ?? WeekResolver.dateKey(WeekResolver.sundayForDate(Date()))
        }
        Task { await loadWeekData() }
    }

    func loadWeekData() async {
        guard !selectedWeek.isEmpty else { return }
        errorMessage = ""
        do {
            let bundle = try await WeeklyDataStore.shared.loadWeek(weekLabel: selectedWeek)
            weekBundle = bundle
            let weekKey = bundle.key
            bookmarkedUrls = await BookmarkStore.shared.loadBookmarks(for: weekKey)
            rebuildOptions()
            updateArticles()
        } catch {
            errorMessage = "週データの読み込みに失敗しました。"
        }
    }

    func rebuildOptions() {
        guard let bundle = weekBundle else { return }
        let articles = bundle.articles
        orgOptions = FilterEngine.orgOptions(from: articles, sortMode: orgSortMode)
        industryOptions = FilterEngine.industryOptions(from: filteredForIndustry(articles))
        keywordOptions = FilterEngine.keywordOptions(from: filteredForKeywords(articles))
    }

    private func filteredForIndustry(_ articles: [Article]) -> [Article] {
        if depMode == .keywordToIndustry {
            let state = keywordState
            if state.hasAny {
                return FilterEngine.applyFilters(articles: articles, selectedOrg: "", selectedIndustry: "", keywordState: state, bookmarkOnly: false, bookmarkedUrls: [])
            }
        }
        return articles
    }

    private func filteredForKeywords(_ articles: [Article]) -> [Article] {
        if depMode == .industryToKeyword {
            let industry = selectedIndustry.trimmingCharacters(in: .whitespacesAndNewlines)
            if !industry.isEmpty {
                return FilterEngine.applyFilters(articles: articles, selectedOrg: "", selectedIndustry: industry, keywordState: KeywordFilterState(), bookmarkOnly: false, bookmarkedUrls: [])
            }
        }
        return articles
    }

    func updateArticles() {
        guard let bundle = weekBundle else { return }
        let hasFilters = !selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !selectedIndustry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || keywordState.hasAny
            || bookmarkOnly
        if !hasFilters {
            articles = []
            return
        }
        let filtered = FilterEngine.applyFilters(
            articles: bundle.articles,
            selectedOrg: selectedOrg,
            selectedIndustry: bookmarkOnly ? "" : selectedIndustry,
            keywordState: bookmarkOnly ? KeywordFilterState() : keywordState,
            bookmarkOnly: bookmarkOnly,
            bookmarkedUrls: bookmarkedUrls
        )
        articles = filtered
    }

    var keywordState: KeywordFilterState {
        KeywordFilterState(keyword: selectedKeyword, keywordAnd: keywordAnd, keywordOr: keywordOr)
    }

    func clearAnalysis() {
        analysisHTML = ""
    }

    func toggleBookmark(article: Article) {
        Task {
            let weekKey = weekBundle?.key ?? selectedWeek
            let isBookmarked = bookmarkedUrls.contains(article.url)
            let updated = await BookmarkStore.shared.toggle(url: article.url, weekKey: weekKey, isBookmarked: !isBookmarked)
            bookmarkedUrls = updated
            updateArticles()
        }
    }

    func isBookmarked(_ article: Article) -> Bool {
        bookmarkedUrls.contains(article.url)
    }

    func analyze() {
        Task {
            await analyzeAsync()
        }
    }

    func analyzeAsync() async {
        guard let bundle = weekBundle else { return }
        errorMessage = ""
        let noFilters = selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && selectedIndustry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !keywordState.hasAny
        if noFilters {
            errorMessage = "企業名か、産業/キーワードを選択してください。"
            return
        }

        let weekKey = bundle.key
        let label = displayLabel
        let keywordLabel = keywordState.label
        let cacheKey = CacheKeyBuilder.build(
            weekKey: weekKey,
            label: label,
            model: selectedModel,
            profile: selectedPrompt,
            industry: selectedIndustry,
            keywordLabel: keywordLabel
        )

        let isLatestLabel = selectedWeek.lowercased() == "latest"
        let latestKey = WeekResolver.resolveLatestWeekFromFiles().map { WeekResolver.dateKey($0) }
        let treatNoCache = isLatestLabel || (latestKey == weekKey)
        let cached = await LLMCache.shared.loadMarkdown(for: cacheKey)

        let shouldUseCache = !regenerate && !treatNoCache && cached != nil
        let markdown: String
        if shouldUseCache {
            markdown = cached ?? ""
        } else {
            do {
                isLoading = true
                let editorial = buildEditorialPayload(from: articles)
                let periodLabel = "\(WeekResolver.dateKey(bundle.start))～\(WeekResolver.dateKey(bundle.end))の週"
                let asOfDate = WeekResolver.dateKey(bundle.end)
                let (system, user) = EditorialPromptBuilder.build(
                    articles: editorial,
                    periodLabel: periodLabel,
                    asOfDate: asOfDate,
                    profileId: selectedPrompt,
                    modelId: selectedModel
                )
                let response = try await TimeLogger.measureAsync("llm-\(selectedModel)") {
                    try await LLMService.chat(model: selectedModel, system: system, user: user)
                }
                markdown = response
                if !treatNoCache {
                    await LLMCache.shared.saveMarkdown(markdown, key: cacheKey)
                }
            } catch {
                isLoading = false
                errorMessage = "LLMの分析に失敗しました。"
                return
            }
        }
        let html = AnalysisRenderer.renderHTML(from: markdown, model: selectedModel, articles: buildEditorialPayload(from: articles))
        let wrapped = wrapAnalysisHTML(html, label: label, model: selectedModel, includeElapsed: !treatNoCache)
        analysisHTML = wrapped
        isLoading = false
    }

    private func buildEditorialPayload(from articles: [Article]) -> [EditorialArticlePayload] {
        articles.enumerated().map { idx, article in
            EditorialArticlePayload(
                id: idx + 1,
                title: article.title,
                publisher: article.source,
                publishedAt: WeekResolver.dateKey(article.date),
                url: article.url,
                summary: article.summary,
                signals: signals(for: article)
            )
        }
    }

    private func signals(for article: Article) -> [String] {
        let t = "\(article.title) \(article.summary)"
        let mainstreamWords = ["日経", "日本経済新聞", "Bloomberg", "ブルームバーグ", "ロイター", "Reuters", "CNET", "ITmedia", "Impress", "朝日", "毎日", "読売", "NHK", "WSJ", "The Verge", "CNBC"]
        var sig: [String] = []
        if mainstreamWords.contains(where: { article.source.contains($0) }) {
            sig.append("mainstream")
        }
        if ["発表", "正式", "提供開始", "発売", "価格", "主要機能", "新製品", "リリース"].contains(where: { t.contains($0) }) {
            sig.append("classic")
        }
        if ["解説", "とは", "徹底", "レビュー", "比較", "仕組み", "アーキテクチャ", "設計", "詳細", "ティアダウン", "ベンチマーク"].contains(where: { t.contains($0) }) {
            sig.append("explainer")
        }
        if ["噂", "リーク", "流出", "leak", "rumor"].contains(where: { t.contains($0) }) {
            sig.append("rumor")
        }
        if !sig.contains("mainstream") && (sig.contains("explainer") || sig.contains("rumor")) {
            sig.append("niche")
        }
        return sig
    }

    private func wrapAnalysisHTML(_ html: String, label: String, model: String, includeElapsed: Bool) -> String {
        let header = "<hr style='margin: 0 0 24px; border: none; border-top: 1px solid #222;'>" +
            "<h1 style='font-size: 1.8em; line-height:1.2; margin: 0 0 12px;'>AIさくっとまとめ / \(label)</h1>"
        let meta = "<div style='margin-top: 20px; font-size: 0.9em; color: #555;'>Analyzed by \(model)</div>"
        return """
        <!doctype html>
        <html lang="ja">
        <head>
            <meta charset="utf-8" />
        </head>
        <body style='font-family: sans-serif; max-width: 900px; margin: auto; line-height: 1.6;'>
            \(header)
            <div>\(html)</div>
            \(meta)
        </body>
        </html>
        """
    }

    var displayLabel: String {
        if bookmarkOnly {
            return "お気に入り"
        }
        let org = selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines)
        if !org.isEmpty {
            return org
        }
        let industry = selectedIndustry.trimmingCharacters(in: .whitespacesAndNewlines)
        let keywordLabel = keywordState.label
        if !industry.isEmpty && !keywordLabel.isEmpty {
            return "\(industry)＆\(keywordLabel)"
        }
        if !industry.isEmpty {
            return industry
        }
        if !keywordLabel.isEmpty {
            return keywordLabel
        }
        return "（未選択）"
    }
}

enum DependencyMode: String, CaseIterable {
    case industryToKeyword
    case keywordToIndustry

    var label: String {
        switch self {
        case .industryToKeyword: return "産業 → キーワード"
        case .keywordToIndustry: return "キーワード → 産業"
        }
    }
}
