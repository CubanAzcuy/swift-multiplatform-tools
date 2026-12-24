// swift-tools-version:6.0
import Foundation
import PackageDescription

// A Swift Multiplatform app. source/ is the app: every module is a folder, and what only one platform needs is in the module's folder
// android, apple or linux. platform/ has each platform's own project and start.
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

// The libraries come from GitHub; Package.resolved keeps which version, `swift package update` brings the newest. To work on them too, put their
// repos side by side and set SWIFT_MULTIPLATFORM_LOCAL to that folder.
func library(_ repo: String) -> Package.Dependency {
    Context.environment["SWIFT_MULTIPLATFORM_LOCAL"].map { .package(path: "\($0)/\(repo)") } ?? .package(url: "https://github.com/CubanAzcuy/\(repo).git", branch: "main")
}
let ui = Target.Dependency.product(name: "SwiftMultiplatform", package: "swift-multiplatform")

let package = Package(
    name: "__PRODUCT__",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14)],
    products: [.library(name: "SharedApp", targets: ["SharedApp"])],        // for the Xcode project in platform/ios
    dependencies: [library("swift-multiplatform")],
    targets: [
        module("Core", "source/core"),
        module("AppData", "source/data", ["Core"]),        // not "Data": Foundation has a type of that name
        module("FeatureHome", "source/feature/home", ["Core", "AppData", ui]),
        // swift-multiplatform module: new ones come above this line
        module("SharedApp", "source/app", ["Core", "AppData", "FeatureHome", ui]),
        .testTarget(name: "CoreTests", dependencies: ["Core"], path: "tests/core"),
    ],
    swiftLanguageModes: [.v5]
)

// The starts. On Apple platforms that is the Xcode project.
switch platform {
case "android":
    package.products = [.library(name: "__PRODUCT__", type: .dynamic, targets: ["AndroidApp"])]
    package.targets.append(.target(name: "AndroidApp", dependencies: ["SharedApp", ui], path: "platform/android/swift"))
case "linux":
    package.products = [.executable(name: "__PRODUCT__-linux", targets: ["LinuxApp"])]
    package.targets.append(.executableTarget(name: "LinuxApp", dependencies: ["SharedApp", ui], path: "platform/linux"))
default: break
}
