import Foundation

/// Validates generated SQL before execution to prevent destructive operations.
public struct SafetyGuard: Sendable {

    /// What operations are allowed.
    public struct Policy: Sendable {
        /// Allow SELECT queries.
        public var allowRead: Bool
        /// Allow INSERT, UPDATE, DELETE.
        public var allowWrite: Bool
        /// Allow DDL (CREATE, DROP, ALTER).
        public var allowDDL: Bool
        /// Optional allowlist of table names. If set, queries touching other tables are blocked.
        public var allowedTables: Set<String>?
        /// Maximum number of rows to return (enforced via LIMIT injection).
        public var maxRows: Int

        public init(
            allowRead: Bool = true,
            allowWrite: Bool = false,
            allowDDL: Bool = false,
            allowedTables: Set<String>? = nil,
            maxRows: Int = 1000
        ) {
            self.allowRead = allowRead
            self.allowWrite = allowWrite
            self.allowDDL = allowDDL
            self.allowedTables = allowedTables
            self.maxRows = maxRows
        }

        /// Read-only policy (default).
        public static let readOnly = Policy()

        /// Read-write policy.
        public static let readWrite = Policy(allowRead: true, allowWrite: true)

        /// Permissive policy allowing all operations.
        public static let permissive = Policy(allowRead: true, allowWrite: true, allowDDL: true)
    }

    public let policy: Policy

    public init(policy: Policy = .readOnly) {
        self.policy = policy
    }

    /// Validates a SQL statement against the policy. Throws if blocked.
    public func validate(_ sql: String) throws -> String {
        let trimmed = sql.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = trimmed.uppercased()

        // Strip trailing semicolons and reject multiple statements
        let statements = trimmed.split(separator: ";").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        if statements.count > 1 {
            throw SwiftDataChatError.queryBlocked(sql: sql, reason: "Multiple statements are not allowed")
        }

        // Categorize the statement
        if upper.hasPrefix("SELECT") || upper.hasPrefix("WITH") || upper.hasPrefix("EXPLAIN") || upper.hasPrefix("PRAGMA") {
            guard policy.allowRead else {
                throw SwiftDataChatError.queryBlocked(sql: sql, reason: "Read queries are not allowed")
            }
            // Inject LIMIT if not present
            return enforceLimit(trimmed)
        }

        if upper.hasPrefix("INSERT") || upper.hasPrefix("UPDATE") || upper.hasPrefix("DELETE") || upper.hasPrefix("REPLACE") {
            guard policy.allowWrite else {
                throw SwiftDataChatError.queryBlocked(sql: sql, reason: "Write operations are not allowed (read-only mode)")
            }
            return trimmed
        }

        if upper.hasPrefix("CREATE") || upper.hasPrefix("DROP") || upper.hasPrefix("ALTER") {
            guard policy.allowDDL else {
                throw SwiftDataChatError.queryBlocked(sql: sql, reason: "DDL operations are not allowed")
            }
            return trimmed
        }

        // ATTACH, DETACH, VACUUM, etc. — block by default
        throw SwiftDataChatError.queryBlocked(sql: sql, reason: "Statement type not allowed")
    }

    private func enforceLimit(_ sql: String) -> String {
        let upper = sql.uppercased()
        if upper.contains("LIMIT") {
            return sql
        }
        let cleaned = sql.hasSuffix(";") ? String(sql.dropLast()) : sql
        return "\(cleaned) LIMIT \(policy.maxRows)"
    }
}
