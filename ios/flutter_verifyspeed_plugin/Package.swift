// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "flutter_verifyspeed_plugin",
    platforms: [
        .iOS("15.0"),
    ],
    products: [
        .library(name: "flutter-verifyspeed-plugin", targets: ["flutter_verifyspeed_plugin"]),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "flutter_verifyspeed_plugin",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                "VerifySpeed_IOS",
            ]
        ),
        .binaryTarget(name: "VerifySpeed_IOS", path: "VerifySpeed_IOS.xcframework"),
    ]
)
