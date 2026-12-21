import AppKit

let application = NSApplication.shared
let appDelegate = AppDelegate()
// When Xcode hosts the unit tests inside the app, stay inert: no status item, hotkeys or prompts.
if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
    application.delegate = appDelegate
}
application.setActivationPolicy(.accessory)
application.run()
