import Foundation
import AppKit

enum AnalysisRenderer {
    static let sanitizeModels: Set<String> = ["gpt-oss:120b", "gpt-oss:20b"]

    static func renderHTML(from markdown: String, model: String, articles: [EditorialArticlePayload]) -> String {
        var text = markdown
        if sanitizeModels.contains(model) {
            text = coerceJsonishToText(text)
            text = sanitizeMarkdownForOSS(text)
            text = enforceOssStructure(text)
            text = prettifyDenseMarkdown(text)
        }
        if model == "gpt-5.1-2025-11-13" {
            text = text.replacingOccurrences(of: "- ", with: "\n- ")
        }
        text = normalizeCitationLinks(text, articles: articles)
        let html = markdownToHTML(text)
        let linked = linkifyCitationsOutsideTags(html)
        return normalizeInlineEnumerations(linked)
    }

    static func markdownToHTML(_ markdown: String) -> String {
        if let attributed = try? NSAttributedString(markdown: markdown) {
            let range = NSRange(location: 0, length: attributed.length)
            let htmlData = try? attributed.data(from: range, documentAttributes: [.documentType: NSAttributedString.DocumentType.html])
            if let htmlData, let html = String(data: htmlData, encoding: .utf8), !html.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return html
            }
        }
        let escaped = markdown
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return "<pre style='white-space:pre-wrap'>\(escaped)</pre>"
    }

    static func sanitizeMarkdownForOSS(_ text: String) -> String {
        var output = text
        output = output.replacingOccurrences(of: "```[\\s\\S]*?```", with: "", options: .regularExpression)
        var lines: [String] = []
        for line in output.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("|") {
                let cells = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "|"))
                    .split(separator: "|")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                if cells.allSatisfy({ $0.replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "").isEmpty }) {
                    continue
                }
                let flat = cells.filter { !$0.isEmpty }.joined(separator: " — ")
                if !flat.isEmpty {
                    lines.append("- \(flat)")
                }
                continue
            }
            lines.append(String(line))
        }
        output = lines.joined(separator: "\n")
        output = output.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        return output
    }

    static func coerceJsonishToText(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("{") && trimmed.hasSuffix("}") {
            return trimmed
        }
        return text
    }

    static func enforceOssStructure(_ text: String) -> String {
        let required = ["この週の全体像", "主要トピック別の読み解き", "3行まとめ"]
        if required.allSatisfy({ text.contains($0) }) {
            return text
        }
        let lines = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var bullets: [String] = []
        var paras: [String] = []
        for line in lines {
            if line.hasPrefix("-") || line.hasPrefix("・") {
                bullets.append("- \(line.dropFirst().trimmingCharacters(in: .whitespaces))")
            } else {
                paras.append(line)
            }
        }
        var overview: [String] = []
        if let first = paras.first {
            let parts = first.split(separator: "。", omittingEmptySubsequences: true)
            if let a = parts.first { overview.append("- \(a)。") }
            if parts.count > 1 { overview.append("- \(parts[1])。") }
        }
        if overview.isEmpty { overview = Array(bullets.prefix(2)) }
        let topics = Array(bullets.dropFirst(min(2, bullets.count)).prefix(5))
        let summary = Array((overview + topics).prefix(3))
        var out: [String] = []
        out.append("この週の全体像")
        out.append(contentsOf: overview.isEmpty ? ["- （概要）"] : overview)
        out.append("")
        out.append("主要トピック別の読み解き")
        out.append(contentsOf: topics.isEmpty ? ["- （トピック）"] : topics)
        out.append("")
        out.append("3行まとめ")
        out.append(contentsOf: summary)
        return out.joined(separator: "\n")
    }

    static func prettifyDenseMarkdown(_ text: String) -> String {
        var output = text
        output = output.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        return output
    }

    static func normalizeCitationLinks(_ markdown: String, articles: [EditorialArticlePayload]) -> String {
        var text = markdown
        let map = Dictionary(uniqueKeysWithValues: articles.map { ($0.id, $0.url) })
        for (id, url) in map {
            let pattern = "(?<!\\[)【\\s*\(id)\\s*】"
            text = text.replacingOccurrences(of: pattern, with: "[【\(id)】](\(url))", options: .regularExpression)
        }
        text = text.replacingOccurrences(of: "\\[【(\\d{1,3})】\\]\\([^)]*\\)", with: "[【$1】](app://ref/$1)", options: .regularExpression)
        return text
    }

    static func linkifyCitationsOutsideTags(_ html: String) -> String {
        let parts = html.split(whereSeparator: { $0 == "<" || $0 == ">" })
        var result = html
        let pattern = "【\\s*(\\d{1,3})\\s*】"
        result = result.replacingOccurrences(of: pattern, with: "<a href=\"app://ref/$1\">【$1】</a>", options: .regularExpression)
        return result
    }

    static func normalizeInlineEnumerations(_ html: String) -> String {
        return html.replacingOccurrences(of: "(?<!\\n)\\s+(?=([2-9])．\\s)", with: "<br>", options: .regularExpression)
    }
}
