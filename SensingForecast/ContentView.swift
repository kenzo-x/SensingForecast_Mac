//
//  ContentView.swift
//  SensingForecast
//
//  Created by Kenzo Mine on 2026/02/10.
//

import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var viewModel = WeeklyViewModel()
    @State private var expandedTaxonomy = false
    @State private var layoutMode: LayoutMode = .native
    @State private var textScale: CGFloat = 1.0
    @State private var baseFontSize: CGFloat = 14

    var body: some View {
        VStack(spacing: 12) {
            header
            if layoutMode == .native {
                nativeContent
            } else {
                webContent
            }
        }
        .environment(\.customFontSize, baseFontSize * textScale)
        .onAppear { viewModel.bootstrap() }
        .onChange(of: viewModel.selectedWeek) { _ in
            viewModel.clearAnalysis()
            Task { await viewModel.loadWeekData() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sourcePathChanged)) { _ in
            viewModel.bootstrap()
        }
        .onChange(of: viewModel.selectedOrg) { _ in
            if !viewModel.selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                viewModel.selectedIndustry = ""
                viewModel.selectedKeyword = ""
                viewModel.keywordAnd = []
                viewModel.keywordOr = []
            }
            viewModel.rebuildOptions()
            viewModel.updateArticles()
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.selectedIndustry) { _ in
            if !viewModel.selectedIndustry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                viewModel.selectedOrg = ""
            }
            viewModel.rebuildOptions()
            viewModel.updateArticles()
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.selectedKeyword) { _ in
            if !viewModel.selectedKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                viewModel.selectedOrg = ""
            }
            viewModel.rebuildOptions()
            viewModel.updateArticles()
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.depMode) { _ in
            viewModel.rebuildOptions()
        }
        .onChange(of: viewModel.orgSortMode) { _ in
            viewModel.rebuildOptions()
        }
        .onChange(of: viewModel.bookmarkOnly) { _ in
            viewModel.updateArticles()
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.keywordAnd) { _ in
            viewModel.updateArticles()
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.keywordOr) { _ in
            viewModel.updateArticles()
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.selectedModel) { _ in
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.selectedPrompt) { _ in
            viewModel.clearAnalysis()
        }
        .onChange(of: viewModel.regenerate) { _ in
            viewModel.clearAnalysis()
        }
        .frame(minWidth: 820, minHeight: 720)
    }

    private var header: some View {
        HStack {
            Text("🔍 WeekLens")
                .font(.system(size: 20, weight: .bold))
            Spacer()
            HStack(spacing: 8) {
                Text("文字")
                    .scaledFont(.caption)
                Slider(value: $textScale, in: 0.8...1.4, step: 0.05)
                    .frame(width: 120)
                Button("リセット") {
                    textScale = 1.0
                }
                .scaledFont(.caption)
            }
            Picker("Layout", selection: $layoutMode) {
                ForEach(LayoutMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 220)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    private var sectionBackground: Color {
        layoutMode == .web ? Color.white : Color(nsColor: .windowBackgroundColor)
    }

    private var nativeContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                weekPicker
                orgPicker
                taxonomySection
                modelSection
                actionSection
                if !viewModel.errorMessage.isEmpty {
                    Text(viewModel.errorMessage)
                        .foregroundColor(.red)
                }
                if viewModel.isLoading {
                    ProgressView("Thinking…")
                        .padding(.top, 6)
                }
                analysisSection
                articleSection
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var webContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                weekPicker
                orgPicker
                taxonomySection
                modelSection
                actionSection
                if !viewModel.errorMessage.isEmpty {
                    Text(viewModel.errorMessage)
                        .foregroundColor(.red)
                }
                if viewModel.isLoading {
                    ProgressView("Thinking…")
                        .padding(.top, 6)
                }
                analysisSection
                articleSection
            }
            .padding(20)
            .frame(maxWidth: 820, alignment: .topLeading)
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 2)
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .background(Color(nsColor: .systemGray))
        .environment(\.colorScheme, .light)
    }

    private var weekPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("週（日曜始まり）")
                .scaledFont(.headline)
            Picker("週", selection: $viewModel.selectedWeek) {
                ForEach(viewModel.weeks, id: \.self) { week in
                    Text(week).tag(week)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var orgPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("企業名")
                    .scaledFont(.headline)
                Spacer()
                Menu("並び替え: \(viewModel.orgSortMode.label)") {
                    ForEach(OrgSortMode.allCases, id: \.self) { mode in
                        Button(mode.label) { viewModel.orgSortMode = mode }
                    }
                }
            }
            Picker("企業名", selection: $viewModel.selectedOrg) {
                Text("▼選択してください").tag("")
                ForEach(viewModel.orgOptions) { org in
                    Text("\(org.name)（\(org.count)件）").tag(org.name)
                }
            }
        }
        .padding(12)
        .background(sectionBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.3), lineWidth: 1)
        )
    }

    private var taxonomySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                expandedTaxonomy.toggle()
                if expandedTaxonomy {
                    viewModel.selectedOrg = ""
                    viewModel.rebuildOptions()
                    viewModel.updateArticles()
                }
            } label: {
                HStack {
                    Text("産業・キーワード")
                    Spacer()
                    Image(systemName: expandedTaxonomy ? "chevron.down" : "chevron.right")
                }
            }
            .buttonStyle(.plain)
            if expandedTaxonomy {
                VStack(alignment: .leading, spacing: 8) {
                    Text("産業")
                        .scaledFont(.subheadline)
                    Picker("産業", selection: $viewModel.selectedIndustry) {
                        Text("▼選択してください").tag("")
                        ForEach(viewModel.industryOptions) { option in
                            Text("\(option.name)（\(option.count)件）").tag(option.name)
                        }
                    }
                    .disabled(viewModel.bookmarkOnly || !viewModel.selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Text("キーワード")
                        .scaledFont(.subheadline)
                    Picker("キーワード", selection: $viewModel.selectedKeyword) {
                        Text("▼選択してください").tag("")
                        ForEach(viewModel.keywordOptions) { option in
                            Text("\(option.name)（\(option.count)件）").tag(option.name)
                        }
                    }
                    .disabled(viewModel.bookmarkOnly || !viewModel.selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    keywordPresets
                    Picker("従属", selection: $viewModel.depMode) {
                        ForEach(DependencyMode.allCases, id: \.self) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
        }
        .padding(12)
        .background(sectionBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.3), lineWidth: 1)
        )
    }

    private var keywordPresets: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("クイックキーワード（量子系トピック）")
                .scaledFont(.footnote)
                .bold()
            HStack(alignment: .top) {
                VStack(alignment: .leading) {
                    Text("AND（すべて含む）")
                        .scaledFont(.caption)
                    ForEach(["量子","乱数","暗号","機械学習"], id: \.self) { keyword in
                        Toggle(keyword, isOn: Binding(
                            get: { viewModel.keywordAnd.contains(keyword) },
                            set: { isOn in
                                if isOn {
                                    viewModel.keywordAnd.append(keyword)
                                } else {
                                    viewModel.keywordAnd.removeAll { $0 == keyword }
                                }
                            }
                        ))
                        .disabled(viewModel.bookmarkOnly || !viewModel.selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                Spacer()
                VStack(alignment: .leading) {
                    Text("OR（いずれか含む）")
                        .scaledFont(.caption)
                    ForEach(["量子","乱数","暗号","機械学習"], id: \.self) { keyword in
                        Toggle(keyword, isOn: Binding(
                            get: { viewModel.keywordOr.contains(keyword) },
                            set: { isOn in
                                if isOn {
                                    viewModel.keywordOr.append(keyword)
                                } else {
                                    viewModel.keywordOr.removeAll { $0 == keyword }
                                }
                            }
                        ))
                        .disabled(viewModel.bookmarkOnly || !viewModel.selectedOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .padding(8)
        .background(Color.gray.opacity(0.06))
        .cornerRadius(8)
    }

    private var modelSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("使用するモデル")
                .scaledFont(.headline)
            Picker("モデル", selection: $viewModel.selectedModel) {
                ForEach(ModelCatalog.options) { model in
                    Text(model.label).tag(model.id)
                }
            }
            Text("プロンプトのタイプ")
                .scaledFont(.headline)
            Picker("プロンプト", selection: $viewModel.selectedPrompt) {
                ForEach(PromptCatalog.variants) { profile in
                    Text(profile.label).tag(profile.id)
                }
            }
            Text(PromptCatalog.variants.first(where: { $0.id == viewModel.selectedPrompt })?.description ?? "")
                .scaledFont(.footnote)
                .foregroundColor(.secondary)
            Toggle("再生成する", isOn: $viewModel.regenerate)
        }
    }

    private var actionSection: some View {
        HStack {
            Button("🧠 AIさくっとまとめ") {
                viewModel.analyze()
            }
            Button("📄 PDF保存") {
                exportPDF()
            }
            Button(viewModel.bookmarkOnly ? "お気に入り（表示→非表示）" : "お気に入り（非表示→表示）") {
                viewModel.bookmarkOnly.toggle()
            }
            Spacer()
        }
    }

    private var analysisSection: some View {
        Group {
            if viewModel.analysisHTML.isEmpty {
                EmptyView()
            } else {
                WebView(html: viewModel.analysisHTML) { url in
                    if url.scheme == "app", url.host == "ref" {
                        let id = url.lastPathComponent
                        NotificationCenter.default.post(name: .scrollToArticle, object: id)
                    }
                }
                .frame(minHeight: 240)
            }
        }
    }

    private var articleSection: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 12) {
                Text("記事一覧（\(viewModel.articles.count)件）")
                    .scaledFont(.headline)
                ForEach(Array(viewModel.articles.enumerated()), id: \.element.id) { index, article in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            if !viewModel.bookmarkOnly {
                                Text("【\(index + 1)】")
                                    .scaledFont(.subheadline)
                            }
                            Link(article.title, destination: URL(string: article.url) ?? URL(fileURLWithPath: "/"))
                                .scaledFont(.subheadline)
                            Spacer()
                            Button {
                                viewModel.toggleBookmark(article: article)
                            } label: {
                                Image(systemName: viewModel.isBookmarked(article) ? "bookmark.fill" : "bookmark")
                            }
                            .buttonStyle(.plain)
                        }
                        Text("\(WeekResolver.dateKey(article.date)) | \(article.org) | \(article.source)")
                            .scaledFont(.caption)
                            .foregroundColor(.secondary)
                        if !article.summary.isEmpty {
                            if let attributed = try? AttributedString(markdown: article.summary) {
                                Text(attributed)
                                    .scaledFont(.caption)
                            } else {
                                Text(article.summary)
                                    .scaledFont(.caption)
                            }
                        }
                    }
                    .padding(.bottom, 8)
                    .id("\(index + 1)")
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollToArticle)) { note in
                guard let id = note.object as? String else { return }
                withAnimation {
                    proxy.scrollTo(id, anchor: .top)
                }
            }
        }
    }

    private func exportPDF() {
        let label = viewModel.displayLabel
        let week = viewModel.selectedWeek
        let model = viewModel.selectedModel
        let profile = viewModel.selectedPrompt
        let safeLabel = Slugifier.safeSlug(label)
        let profileLabel = profile.isEmpty ? "" : "_\(Slugifier.safeSlug(profile))"
        let modelLabel = model.isEmpty ? "" : "_\(Slugifier.safeSlug(model))"
        let filename = viewModel.bookmarkOnly
            ? "\(week)_お気に入り\(profileLabel)\(modelLabel).pdf"
            : "analysis_\(week)_\(safeLabel)\(profileLabel)\(modelLabel).pdf"

        let html = buildPdfHTML()
        PdfExporter.shared.export(html: html, filename: filename) { result in
            switch result {
            case .success(let url):
                NSWorkspace.shared.activateFileViewerSelecting([url])
            case .failure:
                break
            }
        }
    }

    private func extractBody(from html: String) -> String {
        guard let range = html.range(of: "<body") else { return html }
        guard let start = html.range(of: ">", range: range.upperBound..<html.endIndex) else { return html }
        guard let end = html.range(of: "</body>", range: start.upperBound..<html.endIndex) else { return html }
        return String(html[start.upperBound..<end.lowerBound])
    }

    private func markdownFragment(_ markdown: String) -> String {
        let html = AnalysisRenderer.markdownToHTML(markdown)
        return extractBody(from: html)
    }

    private func buildPdfHTML() -> String {
        var body = ""
        if !viewModel.bookmarkOnly, !viewModel.analysisHTML.isEmpty {
            body += extractBody(from: viewModel.analysisHTML)
        }
        body += "<hr style='margin: 32px 0 24px; border: none; border-top: 1px solid #222;'>"
        body += "<h3>\(viewModel.displayLabel) に関する記事一覧 \(viewModel.selectedWeek)週（\(viewModel.articles.count)件）</h3>"
        for (index, article) in viewModel.articles.enumerated() {
            body += "<div style='margin-bottom: 1em;'>"
            body += "<strong id='ref-\(index + 1)'>【\(index + 1)】<a href='\(article.url)' target='_blank'>\(article.title)</a></strong><br>"
            body += "<span style='font-size: 0.9em; color: #555;'>\(WeekResolver.dateKey(article.date)) | \(article.org) | \(article.source)</span><br>"
            if !article.summary.isEmpty {
                body += "<div style='margin-top: 4px;'>\(markdownFragment(article.summary))</div>"
            }
            body += "</div><hr style='border: none; border-top: 1px solid #ccc; margin: 20px 0;'>"
        }
        return """
        <!doctype html>
        <html lang="ja">
        <head>
            <meta charset="utf-8" />
            <style>
            body { font-family: Helvetica, Arial, sans-serif; font-size: 12px; line-height: 1.4; }
            </style>
        </head>
        <body style='max-width: 900px; margin: auto;'>
            \(body)
        </body>
        </html>
        """
    }
}

enum LayoutMode: String, CaseIterable, Identifiable {
    case native
    case web

    var id: String { rawValue }

    var label: String {
        switch self {
        case .native: return "Native"
        case .web: return "Web"
        }
    }
}

private struct CustomFontSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat = 14
}

private extension EnvironmentValues {
    var customFontSize: CGFloat {
        get { self[CustomFontSizeKey.self] }
        set { self[CustomFontSizeKey.self] = newValue }
    }
}

private struct ScaledFont: ViewModifier {
    @Environment(\.customFontSize) private var customFontSize
    let textStyle: Font.TextStyle

    func body(content: Content) -> some View {
        content.font(.system(size: baseSize * scale))
    }

    private var baseSize: CGFloat {
        switch textStyle {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline: return 17
        case .subheadline: return 15
        case .callout: return 16
        case .caption: return 12
        case .caption2: return 11
        case .footnote: return 13
        default: return 14
        }
    }

    private var scale: CGFloat {
        max(customFontSize / 14, 0.8)
    }
}

private extension View {
    func scaledFont(_ textStyle: Font.TextStyle) -> some View {
        modifier(ScaledFont(textStyle: textStyle))
    }
}

extension Notification.Name {
    static let scrollToArticle = Notification.Name("scrollToArticle")
    static let sourcePathChanged = Notification.Name("sourcePathChanged")
}

#Preview {
    ContentView()
}
