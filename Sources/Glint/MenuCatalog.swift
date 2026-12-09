import AppKit
import ApplicationServices
import GlintCore

/**
 * 菜单栏图标的一次只读快照。
 * 身份和显示设置与临时窗口编号无关，不包含屏幕图像。
 */
struct MenuItemSnapshot: Identifiable {
    let id: String
    let processID: pid_t
    let bundleID: String
    let appName: String
    let title: String
    let frame: CGRect
    let isMovable: Bool
    let visibility: ItemVisibility
}

/**
 * 将真实可见窗口与辅助功能身份配对，避免移动菜单栏在其他屏幕上的离屏副本。
 * 只读取菜单栏额外项目，不遍历文稿窗口，不申请屏幕录制权限。
 */
enum MenuCatalog {
    /**
     * 用辅助功能确定持久身份，再与指定屏幕上真实可见的窗口逐项匹配位置。
     * 单图标或完整对应的多图标可跨屏幕副本匹配；不完整且位置不明时只显示只读条目。
     */
    static func scan(boundary: VisibilityBoundary?, assignments: [String: ItemVisibility], screenBounds: CGRect) -> [MenuItemSnapshot] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let windows = MenuBarWindows.snapshot().filter { $0.processID != ownPID && $0.frame.width < 350 }
        let groups = Dictionary(grouping: windows, by: \.processID)
        let trusted = AXIsProcessTrusted()
        var result: [MenuItemSnapshot] = []

        for (pid, processWindows) in groups {
            guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else { continue }
            let visible = processWindows.filter { $0.isVisible(on: screenBounds) }
                .sorted { $0.frame.midX > $1.frame.midX }
            guard !visible.isEmpty else { continue }
            let name = app.localizedName ?? "未命名应用"
            let bundle = app.bundleIdentifier ?? "process.\(name)"
            let fallbackID = ItemIdentity.key(bundle: bundle, descriptor: "application", occurrence: 0)
            let labels = trusted ? extraLabels(for: pid).sorted { $0.frame.midX > $1.frame.midX } : []
            let reserved = bundle.hasPrefix("com.apple.") || bundle.hasPrefix("process.Control")
            var identified = false

            for (index, label) in labels.enumerated() {
                let window: MenuBarWindow?
                if labels.count == visible.count {
                    window = visible[index]
                } else {
                    window = visible.first { abs($0.frame.midX - label.frame.midX) < 4 }
                }
                guard let window = window else { continue }
                let descriptor = label.identifier.isEmpty ? "slot.\(label.index)" : label.identifier
                let id = ItemIdentity.key(bundle: bundle, descriptor: descriptor, occurrence: 0)
                let saved = assignments[id] ?? (labels.count == 1 ? assignments[fallbackID] : nil) ?? .visible
                let visibility = boundary?.visibility(at: window.frame.midX) ?? saved
                result.append(MenuItemSnapshot(id: id, processID: pid, bundleID: bundle,
                    appName: name, title: label.title.isEmpty ? name : label.title, frame: window.frame,
                    isMovable: !reserved, visibility: visibility))
                identified = true
            }

            if !identified, let window = visible.first {
                result.append(MenuItemSnapshot(id: fallbackID, processID: pid, bundleID: bundle,
                    appName: name, title: name, frame: window.frame, isMovable: false,
                    visibility: boundary?.visibility(at: window.frame.midX) ?? assignments[fallbackID] ?? .visible))
            }
        }
        return result.sorted { $0.frame.midX > $1.frame.midX }
    }

    /**
     * 读取单个应用的菜单栏标签和位置。
     * 每次辅助功能请求有超时限制；无响应应用不会阻塞整个发现过程。
     */
    private static func extraLabels(for pid: pid_t) -> [AXItemLabel] {
        let application = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(application, 0.08)
        guard let value = attribute(application, "AXExtrasMenuBar"),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return [] }
        let extras = value as! AXUIElement
        let children = attribute(extras, kAXChildrenAttribute) as? [AXUIElement] ?? []
        return children.enumerated().compactMap { index, child in
            guard let position = point(attribute(child, kAXPositionAttribute)),
                  let size = size(attribute(child, kAXSizeAttribute)) else { return nil }
            let title = (attribute(child, kAXTitleAttribute) as? String)
                ?? (attribute(child, kAXDescriptionAttribute) as? String) ?? ""
            let identifier = attribute(child, kAXIdentifierAttribute) as? String ?? ""
            return AXItemLabel(index: index, title: title, identifier: identifier, frame: CGRect(origin: position, size: size))
        }
    }

    /**
     * 读取一个辅助功能属性并保留失败为空值的语义。
     * 返回值只在当前扫描中使用，不缓存可变的系统辅助功能对象。
     */
    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    /**
     * 解码系统辅助功能位置。
     * 先验证 CF 类型，避免外部应用返回异常类型时发生强制转换崩溃。
     */
    private static func point(_ value: CFTypeRef?) -> CGPoint? {
        guard let value = value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var result = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &result) ? result : nil
    }

    /**
     * 解码系统辅助功能尺寸。
     * 无法读取的图标不会进入自动移动候选。
     */
    private static func size(_ value: CFTypeRef?) -> CGSize? {
        guard let value = value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var result = CGSize.zero
        return AXValueGetValue(value as! AXValue, .cgSize, &result) ? result : nil
    }
}

/**
 * 保存当前扫描获得的可访问标签。
 * 仅用来把窗口矩形与同位置的菜单栏项目对应起来。
 */
private struct AXItemLabel {
    let index: Int
    let title: String
    let identifier: String
    let frame: CGRect
}
