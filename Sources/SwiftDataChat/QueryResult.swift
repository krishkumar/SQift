import Foundation

/// The result of executing a SQL query.
public struct QueryResult: Equatable, Sendable {
    /// Column names in order.
    public let columns: [String]

    /// Rows as dictionaries mapping column name to string value.
    public let rows: [[String: String]]

    /// The SQL that produced this result.
    public let sql: String

    /// Number of rows returned.
    public var rowCount: Int { rows.count }

    /// Whether the result set is empty.
    public var isEmpty: Bool { rows.isEmpty }

    /// Formats the result as a Markdown table.
    public func asMarkdownTable() -> String {
        guard !columns.isEmpty else { return "_No results._" }
        if rows.isEmpty { return "_Query returned 0 rows._" }

        var lines: [String] = []

        // Header
        lines.append("| " + columns.joined(separator: " | ") + " |")
        lines.append("| " + columns.map { _ in "---" }.joined(separator: " | ") + " |")

        // Rows
        for row in rows {
            let values = columns.map { row[$0] ?? "NULL" }
            lines.append("| " + values.joined(separator: " | ") + " |")
        }

        return lines.joined(separator: "\n")
    }

    /// Formats the result as a plain-text table.
    public func asPlainText() -> String {
        guard !columns.isEmpty else { return "No results." }
        if rows.isEmpty { return "Query returned 0 rows." }

        // Calculate column widths
        var widths = columns.map(\.count)
        for row in rows {
            for (i, col) in columns.enumerated() {
                let value = row[col] ?? "NULL"
                widths[i] = max(widths[i], value.count)
            }
        }

        var lines: [String] = []

        // Header
        let header = columns.enumerated().map { i, col in
            col.padding(toLength: widths[i], withPad: " ", startingAt: 0)
        }.joined(separator: " | ")
        lines.append(header)
        lines.append(widths.map { String(repeating: "-", count: $0) }.joined(separator: "-+-"))

        // Rows
        for row in rows {
            let line = columns.enumerated().map { i, col in
                let value = row[col] ?? "NULL"
                return value.padding(toLength: widths[i], withPad: " ", startingAt: 0)
            }.joined(separator: " | ")
            lines.append(line)
        }

        return lines.joined(separator: "\n")
    }
}
