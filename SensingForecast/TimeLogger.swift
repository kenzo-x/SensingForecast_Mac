import Foundation
import os

enum TimeLogger {
    private static let logger = Logger(subsystem: "SensingForecast", category: "timing")

    static func measure<T>(_ label: String, _ block: () throws -> T) rethrows -> T {
        let start = Date()
        logger.info("[START] \(label)")
        let value = try block()
        let elapsed = Date().timeIntervalSince(start)
        let text = String(format: "%.2f", elapsed)
        logger.info("[END] \(label) took \(text, privacy: .public)s")
        return value
    }

    static func measureAsync<T>(_ label: String, _ block: () async throws -> T) async rethrows -> T {
        let start = Date()
        logger.info("[START] \(label)")
        let value = try await block()
        let elapsed = Date().timeIntervalSince(start)
        let text = String(format: "%.2f", elapsed)
        logger.info("[END] \(label) took \(text, privacy: .public)s")
        return value
    }
}
