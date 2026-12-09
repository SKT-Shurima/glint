import AppKit
import Carbon

/**
 * 持有 Control + Option + 空格的系统注册和当前应用内回退监听。
 * 只通知一次切换动作，不接收模型状态，也不监听或保存用户输入内容。
 */
final class MenuBarShortcut {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var localMonitor: Any?
    private var onToggle: (() -> Void)?

    /**
     * 注册固定快捷键，并返回全局注册是否成功。
     * 全局快捷键被其他应用占用时仍保留窗口内回退；重复注册先释放旧资源。
     */
    func start(onToggle: @escaping () -> Void) -> Bool {
        stop()
        self.onToggle = onToggle
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags
            let matches = event.keyCode == UInt16(kVK_Space)
                && flags.contains([.control, .option])
                && !flags.contains(.command)
                && !flags.contains(.shift)
            guard matches else { return event }
            self?.onToggle?()
            return nil
        }

        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(self).toOpaque()
        let installStatus = InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context = context else { return noErr }
            let shortcut = Unmanaged<MenuBarShortcut>.fromOpaque(context).takeUnretainedValue()
            shortcut.onToggle?()
            return noErr
        }, 1, &type, context, &handler)
        guard installStatus == noErr else { return false }

        let identifier = EventHotKeyID(signature: 0x474C4E54, id: 1)
        let status = RegisterEventHotKey(
            UInt32(kVK_Space),
            UInt32(controlKey | optionKey),
            identifier,
            GetApplicationEventTarget(),
            0,
            &hotKey
        )
        if status != noErr, let handler = handler {
            RemoveEventHandler(handler)
            self.handler = nil
        }
        return status == noErr
    }

    /**
     * 暂停或退出时释放全部快捷键资源，并清除动作回调。
     * 重复停止不注销其他应用的注册，也不会留下捕获旧控制器的本地监听。
     */
    func stop() {
        if let localMonitor = localMonitor {
            NSEvent.removeMonitor(localMonitor)
        }
        if let hotKey = hotKey {
            UnregisterEventHotKey(hotKey)
        }
        if let handler = handler {
            RemoveEventHandler(handler)
        }
        localMonitor = nil
        hotKey = nil
        handler = nil
        onToggle = nil
    }
}
