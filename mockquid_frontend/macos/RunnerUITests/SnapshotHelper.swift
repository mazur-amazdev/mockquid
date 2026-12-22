import Foundation
import XCTest

var snapshotOutputDirectoryOverride: String?

private let snapshotNameRegex = try! NSRegularExpression(
  pattern: "[^a-zA-Z0-9_-]+",
  options: [],
)

private func sanitizeSnapshotName(_ name: String) -> String {
  let range = NSRange(location: 0, length: name.utf16.count)
  return snapshotNameRegex.stringByReplacingMatches(
    in: name,
    options: [],
    range: range,
    withTemplate: "_",
  )
}

func setupSnapshot(_ app: XCUIApplication, waitForAnimations: Bool = true) {
  app.launchArguments.append("-FASTLANE_SNAPSHOT")
  app.launchArguments.append("-ui_testing")
  if waitForAnimations {
    app.launchArguments.append("-FASTLANE_SNAPSHOT_WAIT_FOR_ANIMATIONS")
  }
}

func snapshot(_ name: String, waitForAnimations: Bool = true) {
  snapshot(app: nil, name: name, waitForAnimations: waitForAnimations)
}

func snapshot(app: XCUIApplication?, name: String, waitForAnimations: Bool = true) {
  if waitForAnimations {
    sleep(1)
  }
  let screenshot: XCUIScreenshot
  if let app, app.windows.firstMatch.exists {
    screenshot = app.windows.firstMatch.screenshot()
  } else {
    screenshot = XCUIScreen.main.screenshot()
  }
  let safeName = sanitizeSnapshotName(name)
  let outputDir =
    snapshotOutputDirectoryOverride ??
    ProcessInfo.processInfo.environment["SCREENSHOT_OUTPUT_DIR"]
  if let outputDir, !outputDir.isEmpty {
    let fileManager = FileManager.default
    let dirUrl = URL(fileURLWithPath: outputDir, isDirectory: true)
    try? fileManager.createDirectory(at: dirUrl, withIntermediateDirectories: true)
    let fileUrl = dirUrl.appendingPathComponent("\(safeName).png")
    do {
      try screenshot.pngRepresentation.write(to: fileUrl)
      print("SCREENSHOT_PATH: \(fileUrl.path)")
    } catch {
      // Fall back to attaching in the test result bundle.
    }
  }
  let tmpDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
  let tmpUrl = tmpDir.appendingPathComponent("\(safeName).png")
  do {
    try screenshot.pngRepresentation.write(to: tmpUrl)
    print("SCREENSHOT_PATH: \(tmpUrl.path)")
  } catch {
    // Ignore; will only be available via XCTAttachment.
  }
  let attachment = XCTAttachment(screenshot: screenshot)
  attachment.name = safeName
  attachment.lifetime = .keepAlways
  XCTContext.runActivity(named: "Snapshot: \(attachment.name ?? name)") { activity in
    activity.add(attachment)
  }
}
