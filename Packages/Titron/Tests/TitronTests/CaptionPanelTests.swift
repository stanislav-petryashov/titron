import AppKit
import Testing
@testable import Titron

/// Presses the real subtitle window and pulls it. macOS may refuse its own window drag without an error, so only the new place proves that dragging works.
@MainActor @Suite(.serialized) struct CaptionPanelTests {
    private func pull(_ captions: CaptionPanel, at place: NSPoint, by distance: CGSize) {
        let panel = captions.panel
        var pointer = panel.convertPoint(toScreen: place)
        captions.pointer = { pointer }
        func send(_ type: NSEvent.EventType) {
            panel.sendEvent(NSEvent.mouseEvent(with: type, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        }
        send(.leftMouseDown)
        for _ in 0..<4 {
            pointer.x += distance.width / 4
            pointer.y += distance.height / 4
            send(.leftMouseDragged)
        }
        send(.leftMouseUp)
        pointer.x += 500  // Nobody holds the window any more.
        send(.leftMouseDragged)
    }

    private let sandbox = try! Sandbox()

    private func captions(_ layout: CaptionLayout) -> CaptionPanel {
        _ = NSApplication.shared
        UserDefaults.standard.removeObject(forKey: "frame-\(layout.rawValue)")
        let session = Session(models: try! sandbox.models(.translatorE4B))
        session.captionLayout = layout
        return CaptionPanel(session: session)
    }

    @Test(arguments: CaptionLayout.allCases) func followsThePointerFromAnyPlace(layout: CaptionLayout) {
        let captions = captions(layout), size = captions.panel.frame.size
        for place in [NSPoint(x: size.width / 2, y: size.height / 2), NSPoint(x: 60, y: size.height / 2), NSPoint(x: 80, y: size.height - 18), NSPoint(x: size.width / 2, y: 18)] {
            let before = captions.panel.frame
            pull(captions, at: place, by: CGSize(width: -40, height: 20))
            #expect(captions.panel.frame == before.offsetBy(dx: -40, dy: 20), "pulled at \(place)")
        }
        let saved = UserDefaults.standard.string(forKey: "frame-\(layout.rawValue)").map(NSRectFromString)
        #expect(saved?.origin == captions.panel.frame.origin, "the place is remembered")
    }

    /// The window once began low and rose with every phrase.
    @Test(arguments: CaptionLayout.allCases) func opensInItsFullSize(layout: CaptionLayout) {
        #expect(captions(layout).panel.frame.size == (layout == .bar ? NSSize(width: 760, height: 190) : NSSize(width: 420, height: 540)))
    }

    @Test func theIconAndTheEdgeDoNotMoveTheWindow() {
        let captions = captions(.bar), before = captions.panel.frame
        pull(captions, at: NSPoint(x: before.width - 20, y: before.height - 20), by: CGSize(width: -40, height: 20))
        #expect(captions.panel.frame == before)
        pull(captions, at: NSPoint(x: before.width - 2, y: before.height / 2), by: CGSize(width: -40, height: 0))
        #expect(captions.panel.frame == NSRect(x: before.minX, y: before.minY, width: before.width - 40, height: before.height))
    }

    @Test func comesBackFromADisplayThatIsGone() {
        let captions = captions(.bar)
        captions.panel.setFrameOrigin(NSPoint(x: 30_000, y: 30_000))
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        #expect(NSScreen.screens.contains { $0.frame.contains(captions.panel.frame) })
    }
}
