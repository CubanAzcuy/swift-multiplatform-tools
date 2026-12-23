// swift-tools-version:6.0
import PackageDescription

// Where MetalCompose is. compose-linux says so when it builds on another computer.
let library = Context.environment["METALCOMPOSE_DIR"] ?? "__LIBRARY__"

// One shared target with the screens, and a thin one for each platform.
let package = Package(
    name: "__PRODUCT__",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "__PRODUCT__", type: .dynamic, targets: ["AndroidApp"]),
        .executable(name: "__PRODUCT__-linux", targets: ["LinuxApp"]),
    ],
    dependencies: [.package(name: "MetalCompose", path: library)],
    targets: [
        .target(name: "Shared", dependencies: [.product(name: "MetalCompose", package: "MetalCompose")]),
        .target(name: "AndroidApp", dependencies: ["Shared", .product(name: "MetalCompose", package: "MetalCompose")], path: "Sources/Android",
                // Only what Android calls stays visible, so the linker can drop everything unused.
                linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(library)/Platforms/Android/exports.map"],
                                              .when(platforms: [.android]))]),
        .executableTarget(name: "LinuxApp", dependencies: ["Shared", .product(name: "MetalCompose", package: "MetalCompose")], path: "Sources/Linux"),
        .testTarget(name: "SharedTests", dependencies: ["Shared"]),
    ],
    swiftLanguageModes: [.v5]
)
