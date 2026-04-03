import Foundation

/// Errors thrown by SwiftDataChat.
public enum SwiftDataChatError: Error, LocalizedError {
    /// A SQLite error with the underlying error code and message.
    case sqlite(code: Int32, message: String)

    /// The LLM returned a response that could not be parsed as SQL.
    case noSQLGenerated(response: String)

    /// The generated SQL was rejected by the safety guard.
    case queryBlocked(sql: String, reason: String)

    /// An error from the LLM provider.
    case llmError(String)

    /// Network or HTTP error.
    case networkError(String)

    public var errorDescription: String? {
        switch self {
        case .sqlite(let code, let message):
            return "SQLite error \(code): \(message)"
        case .noSQLGenerated(let response):
            return "LLM did not return valid SQL. Response: \(response.prefix(200))"
        case .queryBlocked(let sql, let reason):
            return "Query blocked: \(reason). SQL: \(sql)"
        case .llmError(let message):
            return "LLM error: \(message)"
        case .networkError(let message):
            return "Network error: \(message)"
        }
    }
}
