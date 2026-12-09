import AppKit

/**
 * 为菜单栏、窗口和应用图标提供同一套紧凑螺旋标志。
 * 菜单栏使用模板图像由系统着色，界面保留独立的彩色图像，避免共享模板状态。
 */
enum BrandAssets {
    /**
     * 从应用资源载入去除透明边距的原始标志。
     * SwiftPM 和独立应用包使用各自的资源入口，缺失时保留系统符号作为可见回退。
     */
    static let mark: NSImage = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        if let url = bundle.url(forResource: "SpiralMark", withExtension: "png", subdirectory: "Assets"),
           let image = try? loadMark(at: url) { return image }
        return NSImage(systemSymbolName: "circle.dashed", accessibilityDescription: "Glint") ?? NSImage()
    }()

    /**
     * 提供适合状态栏高度的单色模板，颜色交给系统随菜单栏外观调整。
     * 使用独立副本，避免模板状态影响窗口中的彩色图像。
     */
    static let menuBar: NSImage = {
        let image = mark.copy() as! NSImage
        image.size = fittedSize(image.size, inside: NSSize(width: 22, height: 16))
        image.isTemplate = true
        image.accessibilityDescription = "Glint"
        return image
    }()

    /**
     * 窗口内使用与菜单栏相同轮廓的绿色渐变标志。
     * 保留原始分辨率，供 SwiftUI 在不同屏幕缩放下绘制。
     */
    static let interfaceMark = colorized(mark)

    /**
     * 读取标志并移除透明留白，使小尺寸菜单栏图像保持正确视觉大小。
     * 只裁去透明边距，不拉伸螺旋或直条；保留少量边缘用于抗锯齿。
     */
    static func loadMark(at url: URL) throws -> NSImage {
        let data = try Data(contentsOf: url)
        guard let bitmap = NSBitmapImageRep(data: data), let original = bitmap.cgImage else {
            throw NSError(domain: "Glint.Brand", code: 1, userInfo: [NSLocalizedDescriptionKey: "无法读取标志资源"])
        }
        guard bitmap.hasAlpha, !bitmap.isPlanar, bitmap.bitsPerSample == 8,
              let pixels = bitmap.bitmapData else {
            return NSImage(cgImage: original, size: NSSize(width: original.width, height: original.height))
        }
        let alpha = bitmap.bitmapFormat.contains(.alphaFirst) ? 0 : bitmap.samplesPerPixel - 1
        var left = bitmap.pixelsWide
        var top = bitmap.pixelsHigh
        var right = -1
        var bottom = -1
        for y in 0..<bitmap.pixelsHigh {
            let rowOffset = y * bitmap.bytesPerRow
            for x in 0..<bitmap.pixelsWide {
                let offset = rowOffset + x * bitmap.samplesPerPixel + alpha
                guard pixels[offset] > 24 else { continue }
                left = min(left, x)
                right = max(right, x)
                top = min(top, y)
                bottom = max(bottom, y)
            }
        }
        guard right >= left, bottom >= top else {
            throw NSError(domain: "Glint.Brand", code: 2, userInfo: [NSLocalizedDescriptionKey: "标志资源没有可见图形"])
        }
        let bounds = CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
            .insetBy(dx: -2, dy: -2)
            .intersection(CGRect(x: 0, y: 0, width: original.width, height: original.height))
        guard let cropped = original.cropping(to: bounds) else {
            throw NSError(domain: "Glint.Brand", code: 3, userInfo: [NSLocalizedDescriptionKey: "无法准备标志图像"])
        }
        return NSImage(cgImage: cropped, size: NSSize(width: cropped.width, height: cropped.height))
    }

    /**
     * 用图像原有透明轮廓承载森林绿到青绿的界面配色。
     * 保留螺旋内部镂空，返回的图像不设置为模板，避免系统覆盖彩色内容。
     */
    static func colorized(_ source: NSImage) -> NSImage {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
            pixelsWide: Int(source.size.width), pixelsHigh: Int(source.size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return source }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        defer { NSGraphicsContext.restoreGraphicsState() }
        let rect = NSRect(origin: .zero, size: source.size)
        source.draw(in: rect)
        context.cgContext.setBlendMode(.sourceIn)
        let gradient = NSGradient(starting: NSColor(calibratedRed: 0.12, green: 0.39, blue: 0.25, alpha: 1),
            ending: NSColor(calibratedRed: 0.10, green: 0.62, blue: 0.54, alpha: 1))
        gradient?.draw(in: rect, angle: 0)
        let image = NSImage(size: source.size)
        image.addRepresentation(bitmap)
        image.isTemplate = false
        return image
    }

    /**
     * 按原始宽高比放入目标尺寸，供菜单栏和应用图标统一使用。
     * 无效尺寸返回零，不对标志做非等比压缩。
     */
    static func fittedSize(_ source: NSSize, inside target: NSSize) -> NSSize {
        guard source.width > 0, source.height > 0 else { return .zero }
        let scale = min(target.width / source.width, target.height / source.height)
        return NSSize(width: source.width * scale, height: source.height * scale)
    }

    /**
     * 为原生打包工具导出 PNG，不改变图像轮廓和透明度。
     * 写入位置由调用方明确提供，失败继续向构建脚本报告。
     */
    static func writePNG(_ image: NSImage, to url: URL) throws {
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let data = bitmap.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "Glint.Brand", code: 4, userInfo: [NSLocalizedDescriptionKey: "无法导出标志图像"])
        }
        try data.write(to: url, options: .atomic)
    }
}
