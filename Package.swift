// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "KitSDK", platforms: [.macOS(.v14)],
    products: [.library(name: "KitSDK", targets: ["KitSDK"])],
    targets: [.target(name: "KitSDK"), .testTarget(name: "KitSDKTests", dependencies: ["KitSDK"])])
