import Foundation

/// Introspects a SQLite database to extract schema information for LLM context.
public struct SchemaIntrospector {

    /// A column in a database table.
    public struct Column: Equatable, Sendable {
        public let name: String
        public let type: String
        public let isNotNull: Bool
        public let isPrimaryKey: Bool
        public let defaultValue: String?
    }

    /// A foreign key relationship.
    public struct ForeignKey: Equatable, Sendable {
        public let fromColumn: String
        public let toTable: String
        public let toColumn: String
    }

    /// Complete schema for a single table.
    public struct TableSchema: Equatable, Sendable {
        public let name: String
        public let columns: [Column]
        public let foreignKeys: [ForeignKey]
        public let rowCount: Int
        public let createSQL: String
    }

    /// Full database schema.
    public struct DatabaseSchema: Equatable, Sendable {
        public let tables: [TableSchema]

        /// Renders the schema as a compact text description suitable for an LLM prompt.
        public func asPromptContext() -> String {
            var lines: [String] = ["DATABASE SCHEMA:", ""]
            for table in tables {
                lines.append("TABLE: \(table.name) (\(table.rowCount) rows)")
                lines.append("  CREATE: \(table.createSQL)")
                lines.append("  COLUMNS:")
                for col in table.columns {
                    var desc = "    - \(col.name) \(col.type)"
                    if col.isPrimaryKey { desc += " PRIMARY KEY" }
                    if col.isNotNull { desc += " NOT NULL" }
                    if let def = col.defaultValue { desc += " DEFAULT \(def)" }
                    lines.append(desc)
                }
                if !table.foreignKeys.isEmpty {
                    lines.append("  FOREIGN KEYS:")
                    for fk in table.foreignKeys {
                        lines.append("    - \(fk.fromColumn) -> \(fk.toTable)(\(fk.toColumn))")
                    }
                }
                lines.append("")
            }
            return lines.joined(separator: "\n")
        }
    }

    private let connection: SQLiteConnection

    public init(connection: SQLiteConnection) {
        self.connection = connection
    }

    /// Introspects the full database schema.
    public func introspect() throws -> DatabaseSchema {
        let tableNames = try fetchTableNames()
        let tables = try tableNames.map { try introspectTable($0) }
        return DatabaseSchema(tables: tables)
    }

    private func fetchTableNames() throws -> [String] {
        let result = try connection.query(
            "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name"
        )
        return result.rows.compactMap { $0["name"] }
    }

    private func introspectTable(_ name: String) throws -> TableSchema {
        let columns = try fetchColumns(for: name)
        let foreignKeys = try fetchForeignKeys(for: name)
        let rowCount = try fetchRowCount(for: name)
        let createSQL = try fetchCreateSQL(for: name)
        return TableSchema(
            name: name,
            columns: columns,
            foreignKeys: foreignKeys,
            rowCount: rowCount,
            createSQL: createSQL
        )
    }

    private func fetchColumns(for table: String) throws -> [Column] {
        let result = try connection.query("PRAGMA table_info('\(table)')")
        return result.rows.map { row in
            Column(
                name: row["name"] ?? "",
                type: row["type"] ?? "",
                isNotNull: row["notnull"] == "1",
                isPrimaryKey: row["pk"] == "1",
                defaultValue: row["dflt_value"]
            )
        }
    }

    private func fetchForeignKeys(for table: String) throws -> [ForeignKey] {
        let result = try connection.query("PRAGMA foreign_key_list('\(table)')")
        return result.rows.map { row in
            ForeignKey(
                fromColumn: row["from"] ?? "",
                toTable: row["table"] ?? "",
                toColumn: row["to"] ?? ""
            )
        }
    }

    private func fetchRowCount(for table: String) throws -> Int {
        let result = try connection.query("SELECT COUNT(*) as count FROM \"\(table)\"")
        return Int(result.rows.first?["count"] ?? "0") ?? 0
    }

    private func fetchCreateSQL(for table: String) throws -> String {
        let result = try connection.query(
            "SELECT sql FROM sqlite_master WHERE type='table' AND name='\(table)'"
        )
        return result.rows.first?["sql"] ?? ""
    }
}
