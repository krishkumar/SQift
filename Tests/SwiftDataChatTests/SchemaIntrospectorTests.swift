import XCTest
@testable import SwiftDataChat

final class SchemaIntrospectorTests: XCTestCase {

    private var connection: SQLiteConnection!

    override func setUp() async throws {
        connection = try SQLiteConnection(path: ":memory:")
        try connection.execute("""
            CREATE TABLE users (
                id INTEGER PRIMARY KEY,
                name TEXT NOT NULL,
                email TEXT NOT NULL,
                age INTEGER
            )
        """)
        try connection.execute("""
            CREATE TABLE posts (
                id INTEGER PRIMARY KEY,
                user_id INTEGER NOT NULL,
                title TEXT NOT NULL,
                body TEXT,
                FOREIGN KEY (user_id) REFERENCES users(id)
            )
        """)
        try connection.execute("INSERT INTO users VALUES (1, 'Alice', 'alice@example.com', 30)")
        try connection.execute("INSERT INTO users VALUES (2, 'Bob', 'bob@example.com', 25)")
        try connection.execute("INSERT INTO posts VALUES (1, 1, 'Hello World', 'First post')")
    }

    func testIntrospectFindsAllTables() throws {
        let introspector = SchemaIntrospector(connection: connection)
        let schema = try introspector.introspect()

        XCTAssertEqual(schema.tables.count, 2)
        XCTAssertEqual(schema.tables.map(\.name), ["posts", "users"])
    }

    func testIntrospectColumns() throws {
        let introspector = SchemaIntrospector(connection: connection)
        let schema = try introspector.introspect()

        let users = schema.tables.first { $0.name == "users" }!
        XCTAssertEqual(users.columns.count, 4)
        XCTAssertEqual(users.columns[0].name, "id")
        XCTAssertTrue(users.columns[0].isPrimaryKey)
        XCTAssertEqual(users.columns[1].name, "name")
        XCTAssertTrue(users.columns[1].isNotNull)
    }

    func testIntrospectForeignKeys() throws {
        let introspector = SchemaIntrospector(connection: connection)
        let schema = try introspector.introspect()

        let posts = schema.tables.first { $0.name == "posts" }!
        XCTAssertEqual(posts.foreignKeys.count, 1)
        XCTAssertEqual(posts.foreignKeys[0].fromColumn, "user_id")
        XCTAssertEqual(posts.foreignKeys[0].toTable, "users")
        XCTAssertEqual(posts.foreignKeys[0].toColumn, "id")
    }

    func testIntrospectRowCounts() throws {
        let introspector = SchemaIntrospector(connection: connection)
        let schema = try introspector.introspect()

        let users = schema.tables.first { $0.name == "users" }!
        XCTAssertEqual(users.rowCount, 2)

        let posts = schema.tables.first { $0.name == "posts" }!
        XCTAssertEqual(posts.rowCount, 1)
    }

    func testPromptContextContainsSchemaInfo() throws {
        let introspector = SchemaIntrospector(connection: connection)
        let schema = try introspector.introspect()
        let context = schema.asPromptContext()

        XCTAssertTrue(context.contains("TABLE: users"))
        XCTAssertTrue(context.contains("TABLE: posts"))
        XCTAssertTrue(context.contains("name TEXT NOT NULL"))
        XCTAssertTrue(context.contains("user_id -> users(id)"))
    }

    func testEmptyDatabase() throws {
        let emptyConn = try SQLiteConnection(path: ":memory:")
        let introspector = SchemaIntrospector(connection: emptyConn)
        let schema = try introspector.introspect()

        XCTAssertTrue(schema.tables.isEmpty)
    }
}
