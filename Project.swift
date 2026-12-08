import ProjectDescription

let project = Project(
  name: "Counter",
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
      name: "Counter",
      destinations: .macOS,
      product: .app,
      bundleId: "com.example.counter",
      deploymentTargets: .macOS("27.0"),
      infoPlist: .extendingDefault(with: [
        "CFBundleShortVersionString": "$(MARKETING_VERSION)",
        "CFBundleVersion": "$(MARKETING_VERSION)",
        "LSApplicationCategoryType": "public.app-category.utilities",
      ]),
      buildableFolders: ["Counter/Resources", "Counter/Sources"],
      settings: .settings(base: [
        "ENABLE_APP_SANDBOX": "YES",
        "MARKETING_VERSION": "1.0.0",
      ])
    ),
    .target(
      name: "CounterTests",
      destinations: .macOS,
      product: .unitTests,
      bundleId: "com.example.counter.tests",
      deploymentTargets: .macOS("27.0"),
      buildableFolders: ["Counter/Tests"],
      dependencies: [.target(name: "Counter")]
    ),
    .target(
      name: "CounterUITests",
      destinations: .macOS,
      product: .uiTests,
      bundleId: "com.example.counter.uitests",
      deploymentTargets: .macOS("27.0"),
      buildableFolders: ["Counter/UITests"],
      dependencies: [.target(name: "Counter")]
    ),
  ]
)
