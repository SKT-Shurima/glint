#if !canImport(XCTest)
import Foundation

/**
 * 在仅安装 Command Line Tools 的机器上承载同一套规则测试。
 * 完整 Xcode 环境仍使用 XCTest；此处不进入应用产品。
 */
class XCTestCase {}

/**
 * 检查相等条件，失败时立即以非零退出码结束检查进程。
 * 保留源码位置，便于从构建日志直接定位失败断言。
 */
func XCTAssertEqual<T: Equatable>(_ left: T, _ right: T, file: StaticString = #filePath, line: UInt = #line) {
    if left != right { fail("预期相等：\(left) / \(right)", file: file, line: line) }
}

/**
 * 检查两个身份或状态确实不同。
 * 用于覆盖持久化标识碰撞等会导致误操作的边界。
 */
func XCTAssertNotEqual<T: Equatable>(_ left: T, _ right: T, file: StaticString = #filePath, line: UInt = #line) {
    if left == right { fail("预期不同：\(left)", file: file, line: line) }
}

/**
 * 要求安全判定明确为真。
 * 不对可选值进行隐式解包，以免把未知状态当成成功。
 */
func XCTAssertTrue(_ value: Bool, file: StaticString = #filePath, line: UInt = #line) {
    if !value { fail("预期为真", file: file, line: line) }
}

/**
 * 要求保护条件明确阻止操作。
 * 主要验证菜单仍打开和用户正在整理时不会自动收起。
 */
func XCTAssertFalse(_ value: Bool, file: StaticString = #filePath, line: UInt = #line) {
    if value { fail("预期为假", file: file, line: line) }
}

/**
 * 检查无效输入被拒绝。
 * 缺失位置应保持未知，不能被替换成一个可移动的默认坐标。
 */
func XCTAssertNil<T>(_ value: T?, file: StaticString = #filePath, line: UInt = #line) {
    if value != nil { fail("预期为空", file: file, line: line) }
}

/**
 * 输出测试失败位置并终止当前检查。
 * 退出只影响命令行测试进程，不操作用户的应用或偏好。
 */
private func fail(_ message: String, file: StaticString, line: UInt) -> Never {
    fputs("FAIL \(file):\(line) \(message)\n", stderr)
    exit(1)
}

/**
 * 验证持久化保护明确拒绝错误操作，未抛错时终止当前检查。
 * 只用于不支持 XCTest 的命令行环境，真实测试场景与 XCTest 保持一致。
 */
func XCTAssertThrowsError<T>(_ expression: @autoclosure () throws -> T, file: StaticString = #filePath, line: UInt = #line) {
    do {
        _ = try expression()
        fail("预期操作抛出错误", file: file, line: line)
    } catch {
        return
    }
}
#endif
