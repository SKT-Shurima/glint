import Foundation

/**
 * 表示用户为图标选择的两种状态。
 * 旧版的两类隐藏设置读取时合并为隐藏，写入时只保留显示和隐藏。
 */
public enum ItemVisibility: String, Codable, CaseIterable, Identifiable {
    case visible, hidden
    public var id: String { rawValue }
    public var title: String { self == .visible ? "显示" : "隐藏" }
    public var symbol: String { self == .visible ? "eye" : "eye.slash" }

    /**
     * 兼容旧版本已保存的隐藏设置。
     * 未知值仍作为损坏数据报告，不擅自把未识别的设置改成显示。
     */
    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        switch try value.decode(String.self) {
        case "visible": self = .visible
        case "hidden", "folded", "concealed": self = .hidden
        default: throw DecodingError.dataCorruptedError(in: value, debugDescription: "无法识别图标显示设置")
        }
    }
}
