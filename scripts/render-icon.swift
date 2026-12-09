import AppKit

/**
 * 将应用共用的螺旋轮廓生成彩色标志和 macOS 图标尺寸集合。
 * 输入资源及输出路径由构建脚本指定，所有中间文件都保存在项目之外。
 */
@main
struct IconRenderer {
    /**
     * 读取一次原始轮廓后生成整套应用图标，保持各尺寸的形状和配色一致。
     * 参数不足或图像无效时终止构建，避免把旧图标悄悄打入新应用。
     */
    static func main() throws {
        guard CommandLine.arguments.count == 4 else {
            throw NSError(domain: "Glint.Icon", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "需要图标目录、原始标志及彩色标志输出路径"])
        }
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let input = URL(fileURLWithPath: CommandLine.arguments[2])
        let mark = BrandAssets.colorized(try BrandAssets.loadMark(at: input))
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try BrandAssets.writePNG(mark, to: URL(fileURLWithPath: CommandLine.arguments[3]))
        for points in [16, 32, 128, 256, 512] {
            for density in [1, 2] {
                let suffix = density == 2 ? "@2x" : ""
                let url = output.appendingPathComponent("icon_\(points)x\(points)\(suffix).png")
                try renderIcon(mark: mark, size: points * density, to: url)
            }
        }
    }

    /**
     * 在浅薄荷色圆角底板上绘制等比居中的彩色标志。
     * 显式创建像素画布，确保非 Retina 与 Retina 构建生成相同尺寸的 PNG。
     */
    private static func renderIcon(mark: NSImage, size: Int, to url: URL) throws {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
            throw NSError(domain: "Glint.Icon", code: 2,
                userInfo: [NSLocalizedDescriptionKey: "无法创建应用图标画布"])
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        defer { NSGraphicsContext.restoreGraphicsState() }
        context.imageInterpolation = .high
        context.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
        let background = NSBezierPath(roundedRect: NSRect(x: 72, y: 72, width: 880, height: 880),
            xRadius: 202, yRadius: 202)
        NSGradient(starting: NSColor(calibratedRed: 0.93, green: 0.98, blue: 0.94, alpha: 1),
            ending: NSColor(calibratedRed: 0.79, green: 0.92, blue: 0.86, alpha: 1))?
            .draw(in: background, angle: -60)
        let fitted = BrandAssets.fittedSize(mark.size, inside: NSSize(width: 634, height: 430))
        mark.draw(in: NSRect(x: (1024 - fitted.width) / 2, y: (1024 - fitted.height) / 2,
            width: fitted.width, height: fitted.height))
        let image = NSImage(size: NSSize(width: size, height: size))
        image.addRepresentation(bitmap)
        try BrandAssets.writePNG(image, to: url)
    }
}
