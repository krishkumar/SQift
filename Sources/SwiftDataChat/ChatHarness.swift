import Foundation

/// Orchestrates natural language conversations with a SQLite database.
///
/// The harness introspects the database schema, constructs prompts for the LLM,
/// executes generated SQL, and returns formatted results.
public final class ChatHarness: @unchecked Sendable {

    /// The result of a chat turn.
    public struct ChatResponse: Sendable {
        /// Natural language explanation from the LLM.
        public let explanation: String
        /// The SQL query that was generated and executed (nil if the LLM didn't generate SQL).
        public let sql: String?
        /// The query result (nil if no SQL was executed).
        public let result: QueryResult?
    }

    /// Configuration for the chat harness.
    public struct Configuration: Sendable {
        /// Safety policy for generated queries.
        public var safetyPolicy: SafetyGuard.Policy
        /// Maximum number of conversation turns to retain for context.
        public var maxHistoryTurns: Int
        /// Whether to include sample rows in the schema context.
        public var includeSampleRows: Bool
        /// Number of sample rows to include per table.
        public var sampleRowCount: Int

        public init(
            safetyPolicy: SafetyGuard.Policy = .readOnly,
            maxHistoryTurns: Int = 20,
            includeSampleRows: Bool = true,
            sampleRowCount: Int = 3
        ) {
            self.safetyPolicy = safetyPolicy
            self.maxHistoryTurns = maxHistoryTurns
            self.includeSampleRows = includeSampleRows
            self.sampleRowCount = sampleRowCount
        }
    }

    private let connection: SQLiteConnection
    private let provider: LLMProvider
    private let config: Configuration
    private let safetyGuard: SafetyGuard
    private let introspector: SchemaIntrospector
    private var history: [ChatMessage] = []

    public init(
        connection: SQLiteConnection,
        provider: LLMProvider,
        configuration: Configuration = Configuration()
    ) {
        self.connection = connection
        self.provider = provider
        self.config = configuration
        self.safetyGuard = SafetyGuard(policy: configuration.safetyPolicy)
        self.introspector = SchemaIntrospector(connection: connection)
    }

    /// Sends a natural language question and returns the response with query results.
    public func ask(_ question: String) async throws -> ChatResponse {
        // Build schema context on first call or if history is empty
        let schema = try introspector.introspect()
        var schemaContext = schema.asPromptContext()

        if config.includeSampleRows {
            schemaContext += try buildSampleRows(schema: schema)
        }

        let systemPrompt = buildSystemPrompt(schemaContext: schemaContext)

        // Add user message to history
        history.append(ChatMessage(role: .user, content: question))

        // Trim history if needed
        if history.count > config.maxHistoryTurns * 2 {
            history = Array(history.suffix(config.maxHistoryTurns * 2))
        }

        // Build messages for the LLM
        var messages: [ChatMessage] = [ChatMessage(role: .system, content: systemPrompt)]
        messages.append(contentsOf: history)

        // Get LLM response
        let response = try await provider.complete(messages: messages)

        // Parse SQL from response
        let sql = extractSQL(from: response)

        var queryResult: QueryResult?
        var explanation = response

        if let sql {
            // Validate and execute
            let validatedSQL = try safetyGuard.validate(sql)
            queryResult = try connection.query(validatedSQL)

            // If the response contained SQL in a code block, the explanation is the surrounding text
            explanation = extractExplanation(from: response)
        }

        // Add assistant response to history
        history.append(ChatMessage(role: .assistant, content: response))

        return ChatResponse(explanation: explanation, sql: sql, result: queryResult)
    }

    /// Clears the conversation history.
    public func reset() {
        history.removeAll()
    }

    // MARK: - Private

    private func buildSystemPrompt(schemaContext: String) -> String {
        """
        You are a helpful SQL assistant. The user will ask questions about their data in a SQLite database. \
        Your job is to translate their natural language questions into SQL queries and explain the results.

        \(schemaContext)

        RULES:
        1. Always respond with a SQL query inside a ```sql code block when the user asks about data.
        2. Write standard SQLite-compatible SQL.
        3. Use only tables and columns that exist in the schema above.
        4. Keep queries efficient — avoid SELECT * when specific columns suffice.
        5. If the question is ambiguous, state your assumptions.
        6. If the question cannot be answered with the available schema, explain why.
        7. Provide a brief natural language explanation alongside the SQL.
        """
    }

    private func buildSampleRows(schema: SchemaIntrospector.DatabaseSchema) throws -> String {
        var lines: [String] = ["", "SAMPLE DATA:", ""]
        for table in schema.tables {
            guard table.rowCount > 0 else { continue }
            let result = try connection.query("SELECT * FROM \"\(table.name)\" LIMIT \(config.sampleRowCount)")
            if !result.isEmpty {
                lines.append("TABLE \(table.name) (first \(min(config.sampleRowCount, result.rowCount)) rows):")
                lines.append(result.asPlainText())
                lines.append("")
            }
        }
        return lines.joined(separator: "\n")
    }

    private func extractSQL(from response: String) -> String? {
        // Look for ```sql ... ``` code blocks
        let pattern = "```sql\\s*\\n([\\s\\S]*?)```"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []),
              let match = regex.firstMatch(in: response, range: NSRange(response.startIndex..., in: response)),
              let range = Range(match.range(at: 1), in: response) else {
            return nil
        }
        let sql = String(response[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        return sql.isEmpty ? nil : sql
    }

    private func extractExplanation(from response: String) -> String {
        // Remove SQL code blocks to get just the explanation text
        let pattern = "```sql[\\s\\S]*?```"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return response
        }
        let cleaned = regex.stringByReplacingMatches(
            in: response,
            range: NSRange(response.startIndex..., in: response),
            withTemplate: ""
        )
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
