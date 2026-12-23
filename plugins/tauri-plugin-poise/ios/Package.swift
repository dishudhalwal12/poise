// swift-tools-version:5.3
import PackageDescription

let package = Package(
  name: "tauri-plugin-poise",
  platforms: [
    .macOS(.v10_13),
    .iOS(.v13),
  ],
  products: [
    .library(
      name: "tauri-plugin-poise",
      type: .static,
      targets: ["tauri-plugin-poise"])
  ],
  dependencies: [
    .package(name: "Tauri", path: "../.tauri/tauri-api")
  ],
  targets: [
    .target(
      name: "tauri-plugin-poise",
      dependencies: [
        .byName(name: "Tauri")
      ],
      path: "Sources")
  ]
)
