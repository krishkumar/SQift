import XCTest
@testable import SwiftDataChat

final class QueryResultTests: XCTestCase {

    func testMarkdownTable() {
        let result = QueryResult(
            columns: ["id", "name"],
            rows: [
                ["id": "1", "name": "Alice"],
                ["id": "2", "name": "Bob"]
            ],
            sql: "SELECT id, name FROM users"
        )

        let markdown = result.asMarkdownTable()
        XCTAssertTrue(markdown.contains("| id | name |"))
        XCTAssertTrue(markdown.contains("| 1 | Alice |"))
        XCTAssertTrue(markdown.contains("| 2 | Bob |"))
    }

    func testPlainTextTable() {
        let result = QueryResult(
            columns: ["id", "name"],
            rows: [
                ["id": "1", "name": "Alice"],
                ["id": "2", "name": "Bob"]
            ],
            sql: "SELECT id, name FROM users"
        )

        let text = result.asPlainText()
        XCTAssertTrue(text.contains("Alice"))
        XCTAssertTrue(text.contains("Bob"))
    }

    func testEmptyResult() {
        let result = QueryResult(columns: ["id"], rows: [], sql: "SELECT id FROM users")
        XCTAssertTrue(result.isEmpty)
        XCTAssertEqual(result.rowCount, 0)
        XCTAssertTrue(result.asMarkdownTable().contains("0 rows"))
    }

    func testNoColumns() {
        let result = QueryResult(columns: [], rows: [], sql: "")
        XCTAssertTrue(result.asMarkdownTable().contains("No results"))
        XCTAssertTrue(result.asPlainText().contains("No results"))
    }

    func testRowCount() {
        let result = QueryResult(
            columns: ["x"],
            rows: [["x": "1"], ["x": "2"], ["x": "3"]],
            sql: "SELECT x"
        )
        XCTAssertEqual(result.rowCount, 3)
        XCTAssertFalse(result.isEmpty)
    }
}
