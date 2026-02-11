import Foundation
import WebKit
import AppKit
import os

final class PdfExporter: NSObject {
    static let shared = PdfExporter()
    private var currentDelegate: WKNavigationDelegate?
    private let logger = Logger(subsystem: "SensingForecast", category: "pdf")

    func export(html: String, filename: String, completion: @escaping (Result<URL, Error>) -> Void) {
        logger.info("[START] pdf-export")
        let webView = WKWebView(frame: .zero)
        let start = Date()
        let delegate = Delegator { [weak webView, weak self] in
            guard let webView else { return }
            let config = WKPDFConfiguration()
            webView.createPDF(configuration: config) { result in
                let elapsed = Date().timeIntervalSince(start)
                let text = String(format: "%.2f", elapsed)
                if let logger = self?.logger {
                    logger.info("[END] pdf-export took \(text, privacy: .public)s")
                }
                switch result {
                case .success(let data):
                    let temp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(filename)
                    do {
                        try data.write(to: temp)
                        completion(.success(temp))
                    } catch {
                        completion(.failure(error))
                    }
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        }
        currentDelegate = delegate
        webView.navigationDelegate = delegate
        webView.loadHTMLString(html, baseURL: nil)
    }

    private final class Delegator: NSObject, WKNavigationDelegate {
        let didFinish: () -> Void
        init(didFinish: @escaping () -> Void) {
            self.didFinish = didFinish
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            didFinish()
        }
    }
}
