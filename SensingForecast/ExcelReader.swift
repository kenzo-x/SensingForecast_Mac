import Foundation
import CoreXLSX

struct ExcelReader {
    struct RowData {
        let values: [String: String]
    }

    static func readRows(fileURL: URL) throws -> [RowData] {
        guard let file = XLSXFile(filepath: fileURL.path) else {
            return []
        }
        let sharedStrings = try file.parseSharedStrings()
        let workbooks = try file.parseWorkbooks()
        guard workbooks.first != nil,
              let wsPath = try file.parseWorksheetPaths().first
        else {
            return []
        }
        let worksheet = try file.parseWorksheet(at: wsPath)
        let rows = worksheet.data?.rows ?? []
        guard !rows.isEmpty else { return [] }

        let headerIndex = findHeaderIndex(rows: rows, sharedStrings: sharedStrings)
        guard headerIndex < rows.count else { return [] }
        let headerRow = rows[headerIndex]
        let headers = headerRow.cells.map { cell -> String in
            cellString(cell, sharedStrings: sharedStrings) ?? ""
        }

        var results: [RowData] = []
        for row in rows[(headerIndex + 1)...] {
            var dict: [String: String] = [:]
            for (idx, cell) in row.cells.enumerated() {
                guard idx < headers.count else { continue }
                let key = headers[idx].trimmingCharacters(in: .whitespacesAndNewlines)
                if key.isEmpty { continue }
                if let value = cellString(cell, sharedStrings: sharedStrings) {
                    dict[key] = value
                }
            }
            if !dict.isEmpty {
                results.append(RowData(values: dict))
            }
        }
        return results
    }

    private static func findHeaderIndex(rows: [Row], sharedStrings: SharedStrings?) -> Int {
        let required = Set(KeywordConstants.requiredColumns)
        for (idx, row) in rows.prefix(10).enumerated() {
            let values = row.cells.compactMap { cellString($0, sharedStrings: sharedStrings) }
            let matches = values.filter { required.contains($0) }
            if matches.count >= 2 {
                return idx
            }
        }
        return 0
    }

    private static func cellString(_ cell: Cell, sharedStrings: SharedStrings?) -> String? {
        if cell.type == .sharedString, let raw = cell.value, let index = Int(raw) {
            if let sharedStrings, index < sharedStrings.items.count {
                return sharedStrings.items[index].text
            }
        }
        if let inline = cell.inlineString?.text, !inline.isEmpty {
            return inline
        }
        if let value = cell.value, !value.isEmpty {
            return value
        }
        return nil
    }
}
