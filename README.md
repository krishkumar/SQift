# SwiftDataChat

Chat with your SQLite data using natural language. First Swift package for LLM-powered text-to-SQL.

## Features

- Schema introspection — automatically reads your tables, columns, types, and foreign keys
- Natural language to SQL — ask questions in plain English, get SQL + results
- Safety guard — read-only by default, configurable write/DDL policies, LIMIT enforcement
- Conversation context — follow-up questions work ("now group that by month")
- Claude (Anthropic) provider built-in, pluggable `LLMProvider` protocol for any backend
- Zero heavy dependencies — just SQLite + URLSession

## Requirements

- Swift 5.9+
- iOS 16+ / macOS 13+ / tvOS 16+ / watchOS 9+

## Installation

### Swift Package Manager

```swift
dependencies: [
    .package(url: "https://github.com/krishkumar/sqift.git", branch: "swiftdatachat")
]
```

Add to your target:

```swift
.target(name: "YourApp", dependencies: [
    .product(name: "SwiftDataChat", package: "sqift")
])
```

## Quick Start

```swift
import SwiftDataChat

// Open your database
let db = try SQLiteConnection(path: "path/to/your.db")

// Set up Claude as the LLM backend
let claude = ClaudeProvider(apiKey: "your-api-key")

// Create the chat harness
let chat = ChatHarness(connection: db, provider: claude)

// Ask questions
let response = try await chat.ask("What are the top 5 customers by total spend?")
print(response.explanation)
print(response.result?.asMarkdownTable() ?? "")
print("SQL: \(response.sql ?? "")")
```

## Configuration

### Safety Policies

```swift
// Read-only (default) — only SELECT queries allowed
let chat = ChatHarness(connection: db, provider: claude)

// Read-write — allows INSERT, UPDATE, DELETE
let chat = ChatHarness(
    connection: db,
    provider: claude,
    configuration: .init(safetyPolicy: .readWrite)
)

// Custom policy
let policy = SafetyGuard.Policy(
    allowRead: true,
    allowWrite: false,
    allowDDL: false,
    allowedTables: ["users", "orders"],  // restrict to specific tables
    maxRows: 500
)
let chat = ChatHarness(
    connection: db,
    provider: claude,
    configuration: .init(safetyPolicy: policy)
)
```

### Custom LLM Provider

```swift
struct MyProvider: LLMProvider {
    func complete(messages: [ChatMessage]) async throws -> String {
        // Call your LLM of choice
    }
}

let chat = ChatHarness(connection: db, provider: MyProvider())
```

### Schema Introspection (standalone)

```swift
let introspector = SchemaIntrospector(connection: db)
let schema = try introspector.introspect()

// Use as LLM context
print(schema.asPromptContext())

// Inspect programmatically
for table in schema.tables {
    print("\(table.name): \(table.rowCount) rows, \(table.columns.count) columns")
}
```

## Architecture

```
User question
    ↓
SchemaIntrospector → database schema + sample rows
    ↓
ChatHarness builds prompt (schema + history + question)
    ↓
LLMProvider (Claude) → generates SQL in ```sql block
    ↓
SafetyGuard validates SQL (read-only, LIMIT, single statement)
    ↓
SQLiteConnection executes query
    ↓
QueryResult → markdown table, plain text, or raw rows
```

## License

MIT
