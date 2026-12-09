// swift-tools-version: 5.8
import PackageDescription

/**
 * 声明原生应用、布局规则和规则测试的构建关系。
 * 最低系统为 macOS 15，应用不依赖第三方包；构建缓存和应用包由构建脚本放在项目外。
 */
let package = Package(
    name: "Glint",
    platforms: [.macOS("15.0")],
    products: [.executable(name: "Glint", targets: ["Glint"])],
    targets: [
        .target(name: "GlintCore"),
        .executableTarget(name: "Glint", dependencies: ["GlintCore"], resources: [.copy("Assets")]),
        .testTarget(name: "GlintCoreTests", dependencies: ["GlintCore"], exclude: ["CheckMain.swift"])
    ]
)
