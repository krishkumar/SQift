import Foundation
import CSQLite

/// Lightweight SQLite connection wrapper for SwiftDataChat.
public final class SQLiteConnection {
    let handle: OpaquePointer

    /// Opens a SQLite database at the given path.
    /// Use ":memory:" for an in-memory database.
    public init(path: String) throws {
        var db: OpaquePointer?
        let result = sqlite3_open(path, &db)
        guard result == SQLITE_OK, let db else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Unknown error"
            if let db { sqlite3_close(db) }
            throw SwiftDataChatError.sqlite(code: result, message: message)
        }
        self.handle = db
    }

    deinit {
        sqlite3_close(handle)
    }

    /// Executes a SQL statement that returns rows.
    public func query(_ sql: String) throws -> QueryResult {
        var stmt: OpaquePointer?
        let prepareResult = sqlite3_prepare_v2(handle, sql, -1, &stmt, nil)
        guard prepareResult == SQLITE_OK, let stmt else {
            let message = String(cString: sqlite3_errmsg(handle))
            throw SwiftDataChatError.sqlite(code: prepareResult, message: message)
        }
        defer { sqlite3_finalize(stmt) }

        let columnCount = Int(sqlite3_column_count(stmt))
        var columns: [String] = []
        for i in 0..<columnCount {
            let name = String(cString: sqlite3_column_name(stmt, Int32(i)))
            columns.append(name)
        }

        var rows: [[String: String]] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            var row: [String: String] = [:]
            for i in 0..<columnCount {
                let value: String
                if let text = sqlite3_column_text(stmt, Int32(i)) {
                    value = String(cString: text)
                } else {
                    value = "NULL"
                }
                row[columns[i]] = value
            }
            rows.append(row)
        }

        return QueryResult(columns: columns, rows: rows, sql: sql)
    }

    /// Executes a SQL statement that does not return rows.
    public func execute(_ sql: String) throws {
        var errorMessage: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(handle, sql, nil, nil, &errorMessage)
        if result != SQLITE_OK {
            let message = errorMessage.map { String(cString: $0) } ?? "Unknown error"
            sqlite3_free(errorMessage)
            throw SwiftDataChatError.sqlite(code: result, message: message)
        }
    }
}
