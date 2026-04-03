import XCTest
@testable import SwiftDataChat

final class SQLiteConnectionTests: XCTestCase {

    func testOpenInMemory() throws {
        let conn = try SQLiteConnection(path: ":memory:")
        try conn.execute("CREATE TABLE t (id INTEGER PRIMARY KEY)")
        let result = try conn.query("SELECT COUNT(*) as c FROM t")
        XCTAssertEqual(result.rows.first?["c"], "0")
    }

    func testInsertAndQuery() throws {
        let conn = try SQLiteConnection(path: ":memory:")
        try conn.execute("CREATE TABLE t (id INTEGER, name TEXT)")
        try conn.execute("INSERT INTO t VALUES (1, 'hello')")
        try conn.execute("INSERT INTO t VALUES (2, 'world')")

        let result = try conn.query("SELECT * FROM t ORDER BY id")
        XCTAssertEqual(result.rowCount, 2)
        XCTAssertEqual(result.columns, ["id", "name"])
        XCTAssertEqual(result.rows[0]["name"], "hello")
        XCTAssertEqual(result.rows[1]["name"], "world")
    }

    func testInvalidSQL() throws {
        let conn = try SQLiteConnection(path: ":memory:")
        XCTAssertThrowsError(try conn.query("SELECT * FROM nonexistent"))
    }

    func testNullValues() throws {
        let conn = try SQLiteConnection(path: ":memory:")
        try conn.execute("CREATE TABLE t (id INTEGER, val TEXT)")
        try conn.execute("INSERT INTO t VALUES (1, NULL)")

        let result = try conn.query("SELECT * FROM t")
        XCTAssertEqual(result.rows[0]["val"], "NULL")
    }
}
