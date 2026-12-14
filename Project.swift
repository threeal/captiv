import ProjectDescription

let project = Project(
  name: "Captiv",
  options: .options(
    disableBundleAccessors: true,
    disableSynthesizedResourceAccessors: true
  ),
  settings: .settings(base: [
    "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
    "SWIFT_VERSION": "6.0",
  ]),
  targets: [
    .target(
      name: "Captiv",
      destinations: .macOS,
      product: .app,
      bundleId: "io.github.threeal.captiv",
      deploymentTargets: .macOS("27.0"),
      infoPlist: .extendingDefault(with: [
        "CFBundleShortVersionString": "$(MARKETING_VERSION)",
        "CFBundleVersion": "$(MARKETING_VERSION)",
        "LSApplicationCategoryType": "public.app-category.games",
        "NSCameraUsageDescription": "Captiv shows the capture card's picture and your camera.",
        "NSMicrophoneUsageDescription": "Captiv plays the capture card's audio through your Mac.",
      ]),
      buildableFolders: ["Captiv/Resources", "Captiv/Sources"],
      dependencies: [.target(name: "CaptivDevices"), .target(name: "CaptivKit")],
      settings: .settings(base: [
        "ENABLE_APP_SANDBOX": "YES",
        "ENABLE_FILE_ACCESS_MOVIES_FOLDER": "readwrite",
        "ENABLE_FILE_ACCESS_PICTURE_FOLDER": "readwrite",
        "ENABLE_RESOURCE_ACCESS_AUDIO_INPUT": "YES",
        "ENABLE_RESOURCE_ACCESS_CAMERA": "YES",
        "MARKETING_VERSION": "0.1.0",
      ])
    ),
    .target(
      name: "CaptivUITests",
      destinations: .macOS,
      product: .uiTests,
      bundleId: "io.github.threeal.captiv.uitests",
      deploymentTargets: .macOS("27.0"),
      buildableFolders: ["Captiv/UITests"],
      dependencies: [.target(name: "Captiv")]
    ),
    .target(
      name: "CaptivDevices",
      destinations: .macOS,
      product: .framework,
      bundleId: "io.github.threeal.captiv.devices",
      deploymentTargets: .macOS("27.0"),
      buildableFolders: ["CaptivDevices/Sources"],
      dependencies: [.target(name: "CaptivKit")]
    ),
    .target(
      name: "CaptivKit",
      destinations: .macOS,
      product: .framework,
      bundleId: "io.github.threeal.captiv.kit",
      deploymentTargets: .macOS("27.0"),
      buildableFolders: ["CaptivKit/Sources"]
    ),
    .target(
      name: "CaptivKitTests",
      destinations: .macOS,
      product: .unitTests,
      bundleId: "io.github.threeal.captiv.kit.tests",
      deploymentTargets: .macOS("27.0"),
      buildableFolders: ["CaptivKit/Tests"],
      dependencies: [.target(name: "CaptivKit")]
    ),
  ]
)
