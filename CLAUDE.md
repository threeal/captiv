This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Captiv is a native macOS app that turns a Mac into a low-latency monitor and recorder for a game console through a USB HDMI capture card, also showing and recording the player's camera and microphone.

## Running the App

Run the app on stand-in inputs for screenshots and hands-on checks, never on the Mac's real devices.
Why: real devices show the user's camera and microphone, trigger macOS permission prompts, and overwrite the user's saved settings.

- Setting `CAPTIV_AUDIO_INPUTS` or `CAPTIV_VIDEO_INPUTS` switches to stand-ins; `makeCaptureModel()` in `Captiv/Sources/CaptivApp.swift` lists every variable.
- Stand-ins neither read nor write saved settings, so launch arguments that set them have no effect, and stand-in inputs never disconnect.
- Drive the app from a throwaway UI test. Pin its window with the launch arguments `-ApplePersistenceIgnoreState YES` and `-NSWindow Frame viewer` followed by a frame like `215 177 1280 720 0 0 1710 1074`, save screenshots with `XCTAttachment(screenshot: app.windows.firstMatch.screenshot())`, and export them from the result bundle with `xcrun xcresulttool`.

Use real devices only when a change depends on real capture, such as formats or frame rates, and ask first. Back up the saved settings with `defaults export io.github.threeal.captiv` beforehand and restore them afterwards.

## Coverage

CI requires 100% line coverage except `Captiv/Sources/CaptivApp.swift` and `CaptivDevices/`, and counts a line as uncovered when any closure on it never ran. Put every decision in `CaptivKit`'s model, where unit tests reach each case, and have views only draw the result.

`CaptivKit/Tests/ContentViewTests.swift` draws `ContentView` in an off-screen window for each state, covering whatever runs while drawing, but not handlers such as button actions or gestures, which run only when a UI test triggers them. Pass a handler no UI test triggers as a method reference, like `set: selection.select`, so drawing covers its line.
These drawings can't check what they show, since SwiftUI leaves a view's accessibility tree empty when read from within its own process, so checks belong in the model's tests.

## UI Tests

Keep UI tests to what only the running app does: keys, pointer moves, clicks and drags, clicking an alert's buttons, and closing or quitting. Cover a new view state with a drawing in `ContentViewTests.swift` instead.
Add a step to one of the existing tests rather than a new test, since each launch costs more than most steps.

The UI tests drive the real pointer and keyboard, so run only the ones a change touches, with `-only-testing:CaptivUITests/ContentViewUITests/<test>`, and leave the full suite to CI.

XCUITest queries match an identifier or a label, so find an element whose label repeats elsewhere, like the two "Sample rate" pop-ups, by identifier alone with `matching(NSPredicate(format: "identifier == '<id>'"))`.
