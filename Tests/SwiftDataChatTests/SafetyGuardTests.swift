import XCTest
@testable import SwiftDataChat

final class SafetyGuardTests: XCTestCase {

    func testReadOnlyAllowsSelect() throws {
        let guard_ = SafetyGuard(policy: .readOnly)
        let result = try guard_.validate("SELECT * FROM users")
        XCTAssertTrue(result.contains("SELECT"))
    }

    func testReadOnlyBlocksInsert() {
        let guard_ = SafetyGuard(policy: .readOnly)
        XCTAssertThrowsError(try guard_.validate("INSERT INTO users VALUES (1, 'test')")) { error in
            guard case SwiftDataChatError.queryBlocked(_, let reason) = error else {
                XCTFail("Expected queryBlocked error"); return
            }
            XCTAssertTrue(reason.contains("read-only"))
        }
    }

    func testReadOnlyBlocksDelete() {
        let guard_ = SafetyGuard(policy: .readOnly)
        XCTAssertThrowsError(try guard_.validate("DELETE FROM users"))
    }

    func testReadOnlyBlocksUpdate() {
        let guard_ = SafetyGuard(policy: .readOnly)
        XCTAssertThrowsError(try guard_.validate("UPDATE users SET name = 'x'"))
    }

    func testReadOnlyBlocksDDL() {
        let guard_ = SafetyGuard(policy: .readOnly)
        XCTAssertThrowsError(try guard_.validate("DROP TABLE users"))
        XCTAssertThrowsError(try guard_.validate("CREATE TABLE foo (id INT)"))
        XCTAssertThrowsError(try guard_.validate("ALTER TABLE users ADD COLUMN x INT"))
    }

    func testReadWriteAllowsInsert() throws {
        let guard_ = SafetyGuard(policy: .readWrite)
        let result = try guard_.validate("INSERT INTO users VALUES (1, 'test')")
        XCTAssertTrue(result.contains("INSERT"))
    }

    func testReadWriteBlocksDDL() {
        let guard_ = SafetyGuard(policy: .readWrite)
        XCTAssertThrowsError(try guard_.validate("DROP TABLE users"))
    }

    func testPermissiveAllowsDDL() throws {
        let guard_ = SafetyGuard(policy: .permissive)
        let result = try guard_.validate("CREATE TABLE foo (id INT)")
        XCTAssertTrue(result.contains("CREATE"))
    }

    func testMultipleStatementsBlocked() {
        let guard_ = SafetyGuard(policy: .permissive)
        XCTAssertThrowsError(try guard_.validate("SELECT 1; DROP TABLE users"))
    }

    func testLimitInjectedWhenMissing() throws {
        let guard_ = SafetyGuard(policy: SafetyGuard.Policy(maxRows: 500))
        let result = try guard_.validate("SELECT * FROM users")
        XCTAssertTrue(result.contains("LIMIT 500"))
    }

    func testLimitNotDuplicatedWhenPresent() throws {
        let guard_ = SafetyGuard(policy: SafetyGuard.Policy(maxRows: 500))
        let result = try guard_.validate("SELECT * FROM users LIMIT 10")
        XCTAssertFalse(result.contains("LIMIT 500"))
        XCTAssertTrue(result.contains("LIMIT 10"))
    }

    func testWithClauseAllowed() throws {
        let guard_ = SafetyGuard(policy: .readOnly)
        let sql = "WITH cte AS (SELECT 1) SELECT * FROM cte"
        let result = try guard_.validate(sql)
        XCTAssertTrue(result.contains("WITH"))
    }

    func testAttachBlocked() {
        let guard_ = SafetyGuard(policy: .permissive)
        XCTAssertThrowsError(try guard_.validate("ATTACH DATABASE 'foo.db' AS foo"))
    }
}
