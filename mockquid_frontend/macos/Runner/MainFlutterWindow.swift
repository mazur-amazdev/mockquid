import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    if let sizeValue = ProcessInfo.processInfo.environment["MOCKQUID_SCREENSHOT_SIZE"] {
      let parts = sizeValue.lowercased().split(separator: "x")
      if parts.count == 2,
         let width = Double(parts[0].trimmingCharacters(in: .whitespaces)),
         let height = Double(parts[1].trimmingCharacters(in: .whitespaces)) {
        DispatchQueue.main.async { [weak self] in
          guard let self else { return }
          let scale = self.screen?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2.0
          let size = NSSize(width: width / scale, height: height / scale)
          self.setContentSize(size)
          self.center()
        }
      }
    }

    super.awakeFromNib()
  }
}
