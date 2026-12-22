import XCTest

final class RunnerUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
    if snapshotOutputDirectoryOverride == nil {
      // <repo>/mockquid_frontend/macos/RunnerUITests/RunnerUITests.swift
      var repoRoot = URL(fileURLWithPath: #filePath)
      for _ in 0..<4 {
        repoRoot.deleteLastPathComponent()
      }
      snapshotOutputDirectoryOverride = repoRoot
        .appendingPathComponent("docs/screenshots")
        .path
    }
  }

  func testDashboardScreenshot() {
    let app = launchApp(page: "dashboard")
    snapshot(app: app, name: "dashboard")
  }

  func testHomeEntryScreenshot() {
    let app = launchApp(page: "home")
    snapshot(app: app, name: "home_entry")
  }

  func testHomeScrolledScreenshot() {
    let app = launchApp(page: "home", scroll: "routes_models")
    sleep(2)
    snapshot(app: app, name: "home_routes_models")
  }

  func testRouteOverrideDialogScreenshot() {
    let app = launchApp(page: "home", dialog: "route_rules")
    sleep(1)
    snapshot(app: app, name: "route_rules_dialog")
  }

  func testModelOverrideDialogScreenshot() {
    let app = launchApp(page: "home", dialog: "model_override")
    sleep(1)
    snapshot(app: app, name: "model_override_dialog")
  }

  private func launchApp(
    page: String,
    dialog: String? = nil,
    scroll: String? = nil
  ) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["MOCKQUID_SCREENSHOT_PAGE"] = page
    app.launchEnvironment["MOCKQUID_DEMO_MODE"] = "1"
    app.launchEnvironment["MOCKQUID_SCREENSHOT_SIZE"] = "1920x1080"
    if let dialog {
      app.launchEnvironment["MOCKQUID_SCREENSHOT_DIALOG"] = dialog
    }
    if let scroll {
      app.launchEnvironment["MOCKQUID_SCREENSHOT_SCROLL"] = scroll
    }
    setupSnapshot(app)
    app.launch()
    let window = app.windows.firstMatch
    XCTAssertTrue(window.waitForExistence(timeout: 8))
    sleep(1)
    return app
  }

}
