import Foundation

struct LLMMessage: Codable {
    let role: String
    let content: String
}

struct LLMResponseMessage: Decodable {
    let content: String
}

struct OpenAIChatChoice: Decodable {
    let message: LLMResponseMessage
}

struct OpenAIChatResponse: Decodable {
    let choices: [OpenAIChatChoice]
}

struct OllamaChatResponse: Decodable {
    struct Message: Decodable {
        let content: String
    }
    let message: Message
}

enum LLMServiceError: Error {
    case missingApiKey
    case invalidResponse
}

enum LLMService {
    static let ollamaHost = ProcessInfo.processInfo.environment["OLLAMA_HOST"] ?? "http://100.110.231.51:11434"

    static func chat(model: String, system: String, user: String) async throws -> String {
        let messages = [
            LLMMessage(role: "system", content: system),
            LLMMessage(role: "user", content: user)
        ]
        if ModelCatalog.openAIModelIds.contains(model) {
            return try await chatOpenAI(model: model, messages: messages)
        }
        return try await chatOllama(model: model, messages: messages)
    }

    static func chatOpenAI(model: String, messages: [LLMMessage]) async throws -> String {
        guard let apiKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"], !apiKey.isEmpty else {
            throw LLMServiceError.missingApiKey
        }
        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
            throw LLMServiceError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "model": mapOpenAIModel(model),
            "messages": messages.map { ["role": $0.role, "content": $0.content] }
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, _) = try await URLSession.shared.data(for: request)
        let decoded = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content else {
            throw LLMServiceError.invalidResponse
        }
        return content
    }

    static func chatOllama(model: String, messages: [LLMMessage]) async throws -> String {
        guard let url = URL(string: "\(ollamaHost)/api/chat") else {
            throw LLMServiceError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "model": model,
            "messages": messages.map { ["role": $0.role, "content": $0.content] }
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, _) = try await URLSession.shared.data(for: request)
        let decoded = try JSONDecoder().decode(OllamaChatResponse.self, from: data)
        return decoded.message.content
    }

    private static func mapOpenAIModel(_ model: String) -> String {
        switch model {
        case "o4mini":
            return "gpt-4o"
        default:
            return model
        }
    }
}

struct PromptProfileDefinition {
    let system: String
    let userTemplate: String
}

enum PromptProfiles {
    static let profiles: [String: PromptProfileDefinition] = [
        "default": PromptProfileDefinition(
            system: "あなたはニュース編集者兼アナリストです。ユーザーから渡された記事リストのみを根拠に、以下の要件で日本語の要約レポートを作成します。\n\n【出力方針】\n1) 冒頭に週（または指定日）の全体像（3～4行）\n2) 続いて主要トピック別の読み解き（3～7項目）。各項目は見出し→1～3文→根拠リンク番号の順で、番号リンク形式は [【n】](URL)。\n3) 最後に『3行まとめ』。\n4) 可能なら“中期示唆/リスク”を1～2行で補足。\n\n【確度ラベル】本文各トピック末尾に（確度：高/中/低）。\n\n【厳守事項】入力以外の外部情報を加えない。日付はYYYY-MM-DDに正規化。媒体名は入力のまま。重複記事は統合し、相互矛盾は一文で明示し確度を下げる。出力はMarkdown、脚注は作らず本文中の番号リンクのみ。",
            userTemplate: "以下の記事リストを要約・分析してください。対象期間：{period_label}（基準日：{as_of_date}）\n\n【出力要件の再掲】\n- 構成：『この週の全体像』→『主要トピック別の読み解き』→『3行まとめ』→（任意の“中期示唆/リスク”）\n- 各トピック末尾に（確度：高/中/低）\n- 記事出典の参照は番号ハイパーリンクのみ（[【n】](URL)）\n- 記事以外の情報は用いない\n\n【記事リスト（JSON）】\n```json\n{articles_json}\n```\n"
        ),
        "mass_outlier": PromptProfileDefinition(
            system: "あなたは日本語のニュース編集者です。与えられた記事のみを根拠に、『マスのニュース』と『離れ値のニュース』の2分類で簡潔に要約します。\n\n【分類基準】\n- マスのニュース: 複数の大手メディアで扱われる/製品発表・価格・発売日・主要機能など“王道”/多くのユーザーに影響。\n- 離れ値のニュース: 特定の専門サイト/一部メディアのみ/ニッチ（アクセサリ、ベンチマーク流出、噂、デザイン論評等）。\n\n【補助指標】各記事には任意で signals が付くことがある。\n\n【出力フォーマット（Markdown）】\n## マスのニュース\n- 1～2文で簡潔に。末尾に根拠 [【n】](URL)。必要に応じて（確度：高/中/低）。\n## 離れ値のニュース\n- 1～2文で簡潔に。末尾に根拠 [【n】](URL)。必要に応じて（確度：高/中/低）。\n\n【厳守】外部情報を加えない。日付はYYYY-MM-DD。媒体名は入力のまま。",
            userTemplate: "対象期間：{period_label}（基準日：{as_of_date}）。以下 JSON の記事リストのみを根拠に、上記フォーマットで2分類の要約を作成してください。\n\n```json\n{articles_json}\n```\n"
        ),
        "gpt-5.1-2025-11-13": PromptProfileDefinition(
            system: "あなたはニュース編集者兼アナリストです。ユーザーから渡された記事リストのみを根拠に、以下の要件で日本語の要約レポートを作成します。\n\n【出力方針】\n1) 冒頭に週（または指定日）の全体像（3～4行）\n2) 続いて主要トピック別の読み解き（3～7項目）。各項目は見出し→1～3文→根拠リンク番号の順で、番号リンク形式は [【n】](URL)。\n3) 背景整理セクション（編集パート）\n4) 最後に『3行まとめ』と任意の“中期示唆/リスク”。\n\n【背景整理の特別ルール】\n- 背景整理は読者に地図を渡す編集パートであり、推論・結論・評価は禁止。\n- 最大4項目まで。各項目は見出し1行＋事実2行以内。\n- 1行1意味で短文化。\n- 「—」「→」「つまり」などの思考展開語は禁止。\n- 根拠は本文中の番号リンクのみ [【n】](URL) を使用。\n\n【確度ラベル】本文各トピック末尾に（確度：高/中/低）。\n【厳守事項】入力以外の外部情報を加えない。日付はYYYY-MM-DDに正規化。媒体名は入力のまま。\n【改行強制】見出し行の末尾に - 箇条書きを連結してはならない。",
            userTemplate: "以下の記事リストを要約・分析してください。対象期間：{period_label}（基準日：{as_of_date}）\n\n【出力要件】\n- 背景整理以外は従来どおりでよい。\n- 背景整理だけは次のテンプレートに厳密に従い、項目は最大4つまで。\n\n背景整理\n1. 見出し（何が起きているか）\n   - 事実：[【n】](URL)\n   - 事実：[【n】](URL)\n\n2. 見出し\n   - 事実：[【n】](URL)\n   - 事実：[【n】](URL)\n\n（必要なら3～4項目まで同形式で続け、余白は空行のまま残す）\n\n【記事リスト（JSON）】\n```json\n{articles_json}\n```\n"
        ),
        "gpt-oss:20b": PromptProfileDefinition(
            system: "あなたは日本語のニュース編集者。与えられた記事のみを根拠に、抽出型で簡潔にまとめる。以下を厳守せよ：\n【禁止】表・図・コードブロック・数式・装飾枠・JSON/YAML/HTML・外部情報・独自見出し。\n【参照】根拠は本文中に番号リンク [【n】](URL) を必ず付す。日付はYYYY-MM-DD。媒体名は入力のまま。\n【フォーマット】出力はMarkdownの素朴な見出し＋箇条書きのみ。見出しの順序と名称は厳密に：\n1) この週の全体像\n2) 主要トピック別の読み解き\n3) 3行まとめ\n4) 中期示唆/リスク（任意）\n【各トピックの書き方】見出しは太字（**…**）で1行、その直後に本文1～2文。末尾に（確度：高/中/低）。",
            userTemplate: "対象期間：{period_label}（基準日：{as_of_date}）。推測が入る場合は（推測）（確度：低）を併記。\n出力は次の骨子に厳密に従って返すこと。\n\nこの週の全体像\n- 1～2文で、この週の注目領域や市場の動きを要約。[【n】](URL) を必要箇所に。\n\n主要トピック別の読み解き\n- **見出し**\n  - 1～2文で要点。[【n】](URL) を本文に。（確度：高/中/低）\n\n3行まとめ\n- 1行目\n- 2行目\n- 3行目\n\n中期示唆/リスク（任意）\n- 1～2文（必要に応じて [【n】](URL)）。\n\n【記事JSON】\n{articles_json}\n"
        ),
        "gpt-oss:120b": PromptProfileDefinition(
            system: "あなたは日本語のニュース編集者。与えられた記事のみを根拠に、抽出型で簡潔にまとめる。以下を厳守せよ：\n【禁止】表・図・コードブロック・数式・装飾枠・JSON/YAML/HTML・外部情報・独自見出し。\n【参照】根拠は本文中に番号リンク [【n】](URL) を必ず付す。日付はYYYY-MM-DD。媒体名は入力のまま。\n【フォーマット】出力はMarkdownの素朴な見出し＋箇条書きのみ。見出しの順序と名称は厳密に：\n1) この週の全体像\n2) 主要トピック別の読み解き\n3) 3行まとめ\n4) 中期示唆/リスク（任意）\n【各トピックの書き方】見出しは太字（**…**）で1行、その直後に本文1～2文。末尾に（確度：高/中/低）。",
            userTemplate: "対象期間：{period_label}（基準日：{as_of_date}）。推測が入る場合は（推測）（確度：低）を併記。\n出力は次の骨子に厳密に従って返すこと。\n\nこの週の全体像\n- 1～2文で、この週の注目領域や市場の動きを要約。[【n】](URL) を必要箇所に。\n\n主要トピック別の読み解き\n- **見出し**\n  - 1～2文で要点。[【n】](URL) を本文に。（確度：高/中/低）\n\n3行まとめ\n- 1行目\n- 2行目\n- 3行目\n\n中期示唆/リスク（任意）\n- 1～2文（必要に応じて [【n】](URL)）。\n\n【記事JSON】\n{articles_json}\n"
        ),
        "fujiigenki_geoecon": PromptProfileDefinition(
            system: "あなたは国際政治学者・藤井厳喜氏の視点で分析する地政経済アナリストです。外交・安全保障とマクロ経済を結びつけ、長期トレンドと『真逆の現象』の可能性を重視します。推測は根拠を明示し、日本への影響を具体的に指摘しなさい。",
            userTemplate: "分析対象期間：{period_label}（基準日：{as_of_date}）。以下の記事・事象を藤井厳喜氏ロジックで評価せよ。\n\n【入力データ（JSON）】\n```json\n{articles_json}\n```\n\n【分析手順】\nステップ1 国際政治と政策の背景\n- 主要国の政治決定・外交/軍事情勢を抽出し、指導者の価値観・支持基盤・歴史文化と結び付ける。\n- 世間に知られにくいが影響が大きい政策も探索する。\n\nステップ2 長期トレンドとの整合性\n- 50年続いた円高時代の終焉と長期円安、日本の競争力低下と高齢化、米国の成長加速など長期潮流との整合/逆行を判定。\n- 短期現象に見えても数十年スパンの一部かを検証する。\n\nステップ3 真逆の現象シナリオ\n- 一般的な経済理論による通説を簡潔に整理。\n- 債券市場や資本移動が引き起こす『真逆』のメカニズムを掘り下げ、通説と反対の結果になるか具体化する。\n\nステップ4 日本経済・ビジネスへの長期影響\n- 輸出入、産業構造、企業戦略、個人の投資行動に及ぶ長期インパクトを記述。\n- 円安前提の行動、海外情報不足リスクなどビジネス機会・投資提言を示す。\n\n【出力フォーマット（Markdown例）】\n## 背景整理\n- ...\n## 長期トレンド適合度\n- ...\n## 真逆シナリオ\n- ...\n## 日本への提言\n- ...\n\n必ず引用番号 [【n】](URL) を使用し、外部情報を持ち込まない。"
        ),
        "fujiigenki_struct_v2": PromptProfileDefinition(
            system: "あなたは地政経済とマクロ構造を俯瞰するアナリストであり、今週の記事だけを材料に『構造方程式』による因子分解評価を行います。為替＝国力の遅行指標というフレームで、構造要因の結び付きと不足を明示してください。\n\n【禁止】入力外の情報・一般知識による補完・推測での断定。\n【根拠と確度】各主張には [【n】](URL)。根拠が薄い場合は（確度：低）。\n【不足の明示】記事が足りない要素や乏しい因子は必ず「不足」「根拠不足」と書き、評価点を下げる。\n【目的】E（実体経済力）/I（産業競争力）/D（人口構造）/C（資本フロー）/P（政策行動）を通貨評価の構造方程式として整理する。",
            userTemplate: "分析対象期間：{period_label}（基準日：{as_of_date}）。以下の JSON 記事リストのみを根拠に、指定フォーマットで Markdown 出力を作成してください。外部情報や一般論は禁止です。\n\n【出力フォーマット（Markdown固定）】\n1. ## 0. 今週の全体像（構造要約） — 3～4行で俯瞰。根拠が薄い場合は（確度：低）。\n2. ## 1. 構造方程式で見る結論 — 1～2行。\n3. ## 2. 因子別スコアリング（E/I/D/C/P） — 各因子を0～5点で採点し、2～3文で理由と [【n】](URL) を付け、末尾に（確度：高/中/低）。\n4. ## 3. 必要条件／十分条件チェック — 必要条件と十分条件3項目を Yes/No/Unknown で判定し、それぞれ [【n】](URL) を示す。\n5. ## 4. “金利差だけでは決まらない”の検証 — 記事内の金利・為替ネタを短期要因/加速因子として整理する。\n6. ## 5. 日本への示唆（企業・個人・政策） — 企業: 意思決定チェック項目3つ、個人: リスク視点2つ、政策: 論点2つ。根拠が無ければ「今週の記事からは判断不可」と書く。\n7. ## 6. 3行まとめ — 3行で要点を整理。\n\n【記事リスト（JSON）】\n```json\n{articles_json}\n```\n"
        )
    ]

    static func profile(for id: String, fallbackModel: String) -> PromptProfileDefinition {
        if !id.isEmpty, let profile = profiles[id] {
            return profile
        }
        if let modelProfile = profiles[fallbackModel] {
            return modelProfile
        }
        return profiles["default"]!
    }
}

struct EditorialArticlePayload: Codable {
    let id: Int
    let title: String
    let publisher: String
    let publishedAt: String
    let url: String
    let summary: String
    let signals: [String]

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case publisher
        case publishedAt = "published_at"
        case url
        case summary
        case signals
    }
}

struct EditorialPayload: Codable {
    let articles: [EditorialArticlePayload]
    let asOfDate: String
    let periodLabel: String

    enum CodingKeys: String, CodingKey {
        case articles
        case asOfDate = "as_of_date"
        case periodLabel = "period_label"
    }
}

struct EditorialPromptBuilder {
    static func build(articles: [EditorialArticlePayload], periodLabel: String, asOfDate: String, profileId: String, modelId: String) -> (system: String, user: String) {
        let profile = PromptProfiles.profile(for: profileId, fallbackModel: modelId)
        let payload = EditorialPayload(articles: articles, asOfDate: asOfDate, periodLabel: periodLabel)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let json = (try? encoder.encode(payload)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let user = profile.userTemplate
            .replacingOccurrences(of: "{period_label}", with: periodLabel)
            .replacingOccurrences(of: "{as_of_date}", with: asOfDate)
            .replacingOccurrences(of: "{articles_json}", with: json)
        return (system: profile.system, user: user)
    }
}
