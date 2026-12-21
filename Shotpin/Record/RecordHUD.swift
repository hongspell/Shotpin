import AppKit

/// The small control strip next to the recording: red dot, elapsed time, stop button.
final class RecordHUD: NSPanel {
    var onStop: (() -> Void)?

    private let timeLabel = NSTextField(labelWithString: "00:00")
    private var timer: Timer?
    private var startDate = Date()
    private static let size = CGSize(width: 118, height: 30)

    /// - Parameter screenRect: the recorded area in AppKit global points.
    init(below screenRect: CGRect, on screenFrame: CGRect) {
        super.init(contentRect: Self.frame(for: screenRect, in: screenFrame),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        contentView = makeContent()
    }

    /// `mm:ss`
    static func format(elapsed: TimeInterval) -> String {
        let seconds = max(Int(elapsed), 0)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    /// Outside the bottom-right corner of the recorded area, kept on the screen.
    static func frame(for screenRect: CGRect, in screenFrame: CGRect) -> CGRect {
        let gap: CGFloat = 8
        var origin = CGPoint(x: screenRect.maxX - size.width, y: screenRect.minY - gap - size.height)
        if origin.y < screenFrame.minY {
            // No room below: sit inside the bottom edge (the HUD is excluded from the recording).
            origin.y = screenRect.minY + gap
        }
        origin.x = min(max(origin.x, screenFrame.minX + gap), screenFrame.maxX - size.width - gap)
        origin.y = min(max(origin.y, screenFrame.minY + gap), screenFrame.maxY - size.height - gap)
        return CGRect(origin: origin, size: size)
    }

    func startTimer() {
        startDate = Date()
        timeLabel.stringValue = Self.format(elapsed: 0)
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        timeLabel.stringValue = Self.format(elapsed: Date().timeIntervalSince(startDate))
    }

    private func makeContent() -> NSView {
        let content = NSView(frame: CGRect(origin: .zero, size: Self.size))
        content.wantsLayer = true
        content.layer?.backgroundColor = CGColor(gray: 0.13, alpha: 0.95)
        content.layer?.cornerRadius = 8

        let dot = NSView(frame: CGRect(x: 12, y: 10, width: 10, height: 10))
        dot.wantsLayer = true
        dot.layer?.backgroundColor = CGColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1)
        dot.layer?.cornerRadius = 5
        content.addSubview(dot)

        timeLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        timeLabel.textColor = .white
        timeLabel.frame = CGRect(x: 30, y: 6, width: 50, height: 18)
        content.addSubview(timeLabel)

        let stop = NSButton(frame: CGRect(x: 84, y: 3, width: 28, height: 24))
        stop.isBordered = false
        stop.image = NSImage(systemSymbolName: "stop.fill", accessibilityDescription: L("menu.stopRecording"))
        stop.contentTintColor = .white
        stop.toolTip = L("menu.stopRecording")
        stop.target = self
        stop.action = #selector(stopClicked)
        content.addSubview(stop)
        return content
    }

    @objc private func stopClicked() {
        onStop?()
    }
}
