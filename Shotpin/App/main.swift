import AppKit

let application = NSApplication.shared
let appDelegate = AppDelegate()
// When Xcode hosts the unit tests inside the app, stay inert: no status item, hotkeys or prompts.
if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
    application.delegate = appDelegate
}
#if DEBUG
if let directory = SelfTest.outputDirectory {
    // Debug-only smoke test of capture and recording; see Support/SelfTest.swift.
    application.delegate = nil
    Task { await SelfTest.run(in: directory) }
}
if let demo = DemoWindows.arguments {
    // Debug-only screenshots of the app's own windows; see Support/DemoWindows.swift.
    application.delegate = nil
    Task { await DemoWindows.run(output: demo.output, assets: demo.assets) }
}
#endif
application.setActivationPolicy(.accessory)
application.run()
