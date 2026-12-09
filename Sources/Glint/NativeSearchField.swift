import AppKit
import SwiftUI
import GlintCore

/**
 * 将原生搜索控件接入过滤状态。
 * 输入、清除按钮和焦点使用系统行为，搜索历史不落盘。
 */
struct NativeSearchField: NSViewRepresentable {
    @Binding var text: String

    /**
     * 创建仅拥有搜索绑定的编辑协调器。
     * 不暴露其他应用状态的更新权限。
     */
    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    /**
     * 创建即时搜索控件并在出现后接收键盘焦点。
     * 只激活本应用的搜索框，不注册额外的全局按键监听。
     */
    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.placeholderString = "搜索图标"
        field.controlSize = .regular
        field.sendsSearchStringImmediately = true
        field.sendsWholeSearchString = false
        field.delegate = context.coordinator
        field.setAccessibilityLabel("搜索图标")
        DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
        return field
    }

    /**
     * 只在状态文本与原生控件不一致时同步。
     * 避免重复赋值打断输入法组合输入。
     */
    func updateNSView(_ nsView: NSSearchField, context: Context) {
        context.coordinator.text = $text
        if nsView.stringValue != text { nsView.stringValue = text }
    }

    /**
     * 转发用户输入和清除操作。
     * 不记录历史或修改菜单栏归属。
     */
    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var text: Binding<String>

        /**
         * 保存唯一需要修改的搜索值。
         */
        init(text: Binding<String>) { self.text = text }

        /**
         * 同步系统搜索框的编辑结果。
         * 忽略其他原生控件发来的通知。
         */
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            text.wrappedValue = field.stringValue
        }
    }
}
