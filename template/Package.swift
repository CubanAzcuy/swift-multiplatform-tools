// swift-tools-version:6.0
import Foundation
import PackageDescription

// A Swift Multiplatform app. Every module is a folder; what only one platform needs is in the module's folder android, apple or linux.
let platform = Context.environment["COMPOSE_PLATFORM"] ?? {
    #if os(Linux)
    "linux"
    #else
    "apple"
    #endif
}()
func module(_ name: String, _ path: String, _ dependencies: [Target.Dependency] = []) -> Target {
    let others = ["android", "apple", "linux", "windows"].filter { $0 != platform }
    return .target(name: name, dependencies: dependencies, path: path,
                   exclude: others.filter { FileManager.default.fileExists(atPath: "\(Context.packageDirectory)/\(path)/\($0)") })
}

let library = Context.environment["METALCOMPOSE_DIR"] ?? "__LIBRARY__"
let ui = Target.Dependency.product(name: "MetalCompose", package: "MetalCompose")

let package = Package(
    name: "__PRODUCT__",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14)],
    products: [.library(name: "SharedApp", targets: ["SharedApp"])],        // for the Xcode project in ios/
    dependencies: [.package(name: "MetalCompose", path: library)],
    targets: [
        module("Core", "core"),
        module("FeatureHome", "feature/home", ["Core", ui]),
        // swift-multiplatform module: new ones come above this line
        module("SharedApp", "app/shared", ["Core", "FeatureHome", ui]),
        .testTarget(name: "CoreTests", dependencies: ["Core"], path: "tests/core"),
    ],
    swiftLanguageModes: [.v5]
)

// The starts. On Apple platforms that is the Xcode project.
switch platform {
case "android":
    package.products = [.library(name: "__PRODUCT__", type: .dynamic, targets: ["AndroidApp"])]
    package.targets.append(.target(name: "AndroidApp", dependencies: ["SharedApp", ui], path: "app/android",
        // Only what Android calls stays visible, so the linker can drop everything unused.
        linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(library)/Platforms/Android/exports.map"], .when(platforms: [.android]))]))
case "linux":
    package.products = [.executable(name: "__PRODUCT__-linux", targets: ["LinuxApp"])]
    package.targets.append(.executableTarget(name: "LinuxApp", dependencies: ["SharedApp", ui], path: "app/linux"))
default: break
}
