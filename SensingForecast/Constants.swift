import Foundation

enum AppConstants {
    static let defaultArticleBasePath = "/Users/kenzomine/Develop/ArticleGathering/output/current"
    static let bookmarksDirectoryName = "_bookmarks"
    static let weeklyCacheDirectoryName = "_weekly_cache"
    static let weeklyFilePrefix = "list_"
    static let articleBasePathKey = "ArticleBasePath"
}

enum KeywordConstants {
    static let keywordColumnCandidates = ["キーワード", "keyword", "Keyword"]
    static let industryColumnCandidates = ["Reserved3", "reserved3", "産業分類", "industry", "Industry"]
    static let orgColumnCandidates = ["組織名", "組織", "企業名", "org", "organization"]
    static let optionalListColumn = "リスト"
    static let includeListValue = "掲載する"
    static let requiredColumns = ["タイトル", "組織名", "出典元", "URL", "日付", "CPS", "Reserved1"]
    static let allTokens: Set<String> = ["-", "_", "ALL", "all", "すべて", "全部"]
    static let keywordSplitPattern = "[,、，;；／/]"
    static let pinnedKeywords = [
        "センサー","AI","カメラ","量子","暗号","乱数","コンピュータ","機械学習","半導体","自動運転","EV","ロボット","メタバース","5G","6G","XR","AR","VR","DX","クラウド","サイバーセキュリティ","IoT","ビッグデータ","ブロックチェーン","NFT","Web3","FinTech","スタートアップ","MaaS","スマートシティ","スマートファクトリー","ESG","脱炭素","カーボンニュートラル","SDGs"
    ]
}

struct ModelOption: Identifiable, Hashable {
    let id: String
    let label: String
}

struct PromptProfile: Identifiable, Hashable {
    let id: String
    let label: String
    let description: String
}

enum ModelCatalog {
    static let options: [ModelOption] = [
        .init(id: "o4mini", label: "o4 Mini"),
        .init(id: "gpt-4.1-mini", label: "GPT-4.1 Mini"),
        .init(id: "gpt-4.1", label: "GPT-4.1"),
        .init(id: "gpt-5-mini-2025-08-07", label: "GPT-5 Mini (2025-08-07)"),
        .init(id: "gpt-5-2025-08-07", label: "GPT-5 (2025-08-07)"),
        .init(id: "gpt-5.1-2025-11-13", label: "GPT-5.1 (2025-11-13)"),
        .init(id: "gemma3:27b", label: "Gemma 3 27B"),
        .init(id: "gemma3:12b", label: "Gemma 3 12B"),
        .init(id: "gpt-oss:20b", label: "GPT-OSS 20B"),
        .init(id: "gpt-oss:120b", label: "GPT-OSS 120B")
    ]

    static let openAIModelIds: Set<String> = [
        "o4mini",
        "gpt-4.1-mini",
        "gpt-4.1",
        "gpt-5-mini-2025-08-07",
        "gpt-5-2025-08-07",
        "gpt-5.1-2025-11-13"
    ]
}

enum PromptCatalog {
    static let variants: [PromptProfile] = [
        .init(id: "", label: "自動（モデルに合わせる）", description: "選択したLLMに最適化された既定プロンプトを自動で使います（推奨）。"),
        .init(id: "default", label: "標準サマリー", description: "この週の全体像→主要トピック→3行まとめ→中期示唆の定型でまとめます。"),
        .init(id: "mass_outlier", label: "マス/離れ値 2分類", description: "王道ニュースとニッチな離れ値の2軸で整理します。"),
        .init(id: "fujiigenki_geoecon", label: "藤井厳喜ロジック", description: "国際政治と長期円安トレンドを踏まえた地政経済分析を行います。"),
        .init(id: "fujiigenki_struct_v2", label: "藤井ロジック Ver.2（構造方程式版）", description: "為替を結果変数として、E/I/D/C/Pの因子分解と必要条件・十分条件で評価します。"),
        .init(id: "gpt-5.1-2025-11-13", label: "GPT-5.1 背景整理付き", description: "背景整理セクションを含むGPT-5.1専用プロンプトを使います。")
    ]
}
