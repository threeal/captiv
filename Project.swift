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
      ]),
      buildableFolders: ["Captiv/Resources", "Captiv/Sources"],
      settings: .settings(base: [
        "ENABLE_APP_SANDBOX": "YES",
        "MARKETING_VERSION": "0.1.0",
      ])
    ),
    .target(
      name: "CaptivTests",
      destinations: .macOS,
      product: .unitTests,
      bundleId: "io.github.threeal.captiv.tests",
      deploymentTargets: .macOS("27.0"),
      buildableFolders: ["Captiv/Tests"],
      dependencies: [.target(name: "Captiv")]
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
  ]
)
