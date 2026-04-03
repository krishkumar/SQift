import Foundation

/// A message in a conversation.
public struct ChatMessage: Sendable {
    public enum Role: String, Sendable {
        case system
        case user
        case assistant
    }

    public let role: Role
    public let content: String

    public init(role: Role, content: String) {
        self.role = role
        self.content = content
    }
}

/// Protocol for LLM backends that can generate SQL from natural language.
public protocol LLMProvider: Sendable {
    /// Sends a conversation to the LLM and returns the assistant's response.
    func complete(messages: [ChatMessage]) async throws -> String
}

/// Claude (Anthropic) LLM provider using the Messages API directly via URLSession.
public struct ClaudeProvider: LLMProvider, Sendable {
    public let apiKey: String
    public let model: String
    public let maxTokens: Int
    private let baseURL: String

    public init(
        apiKey: String,
        model: String = "claude-sonnet-4-20250514",
        maxTokens: Int = 1024,
        baseURL: String = "https://api.anthropic.com"
    ) {
        self.apiKey = apiKey
        self.model = model
        self.maxTokens = maxTokens
        self.baseURL = baseURL
    }

    public func complete(messages: [ChatMessage]) async throws -> String {
        let url = URL(string: "\(baseURL)/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        // Separate system message from conversation messages
        let systemMessage = messages.first { $0.role == .system }?.content
        let conversationMessages = messages.filter { $0.role != .system }

        var body: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "messages": conversationMessages.map { msg in
                ["role": msg.role.rawValue, "content": msg.content] as [String: Any]
            }
        ]
        if let system = systemMessage {
            body["system"] = system
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw SwiftDataChatError.networkError("Invalid response")
        }

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown"
            throw SwiftDataChatError.llmError("HTTP \(httpResponse.statusCode): \(errorBody)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let firstBlock = content.first,
              let text = firstBlock["text"] as? String else {
            throw SwiftDataChatError.llmError("Could not parse response")
        }

        return text
    }
}
