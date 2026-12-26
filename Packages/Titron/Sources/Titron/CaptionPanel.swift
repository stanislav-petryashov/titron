import SwiftUI

/// The two shapes of the subtitle window. Each keeps its own size and place.
enum CaptionLayout: String, CaseIterable {
    case bar, column

    var title: LocalizedStringKey { self == .bar ? "Bar" : "Column" }
    var other: CaptionLayout { self == .bar ? .column : .bar }
    /// Two Russian lines and the English fit even with large text.
    var smallest: NSSize { self == .bar ? NSSize(width: 480, height: 160) : NSSize(width: 340, height: 280) }
    var largest: NSSize { self == .bar ? NSSize(width: 1000, height: 320) : NSSize(width: 560, height: 720) }

    func firstFrame(on screen: NSRect) -> NSRect {
        self == .bar ? NSRect(x: screen.midX - 380, y: screen.minY + 96, width: 760, height: 190)
            : NSRect(x: screen.maxX - 444, y: screen.midY - 270, width: 420, height: 540)
    }

    /// The nearest frame within the limits and wholly on the screen: a display may be gone since the frame was saved.
    func fit(_ frame: NSRect, on screen: NSRect) -> NSRect {
        let width = min(max(frame.width, smallest.width), largest.width, screen.width), height = min(max(frame.height, smallest.height), largest.height, screen.height)
        return NSRect(x: min(max(frame.minX, screen.minX), screen.maxX - width), y: min(max(frame.minY, screen.minY), screen.maxY - height), width: width, height: height)
    }
}

/// An edge or a corner of the window. `x`: -1 left, 1 right; `y`: -1 bottom, 1 top.
struct WindowEdge: Equatable {
    var x = 0, y = 0
    var isCorner: Bool { x != 0 && y != 0 }

    init?(near point: NSPoint, in size: NSSize) {
        let near = { (value: CGFloat, length: CGFloat, reach: CGFloat) in value < reach ? -1 : value > length - reach ? 1 : 0 }
        (x, y) = (near(point.x, size.width, 12), near(point.y, size.height, 12))
        if x != 0 { y = near(point.y, size.height, 28) } else if y != 0 { x = near(point.x, size.width, 28) }
        if x == 0, y == 0 { return nil }
    }

    var cursor: NSCursor {
        let position: NSCursor.FrameResizePosition = switch (x, y) {
        case (-1, 1): .topLeft
        case (0, 1): .top
        case (1, 1): .topRight
        case (-1, 0): .left
        case (1, 0): .right
        case (-1, -1): .bottomLeft
        case (0, -1): .bottom
        default: .bottomRight
        }
        return .frameResize(position: position, directions: .all)
    }

    init?(from old: NSRect, to new: NSRect) {
        x = old.minX != new.minX ? -1 : old.maxX != new.maxX ? 1 : 0
        y = old.minY != new.minY ? -1 : old.maxY != new.maxY ? 1 : 0
        if x == 0, y == 0 { return nil }
    }
}

/// macOS ignores the cursor of an app that is not active, and Titron never is.
/// shortcut: an undocumented call, without it the cursor stays an arrow; replace when AppKit offers a public one.
private func allowCursorInBackground() {
    typealias Connection = @convention(c) () -> Int32
    typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    let everywhere = UnsafeMutableRawPointer(bitPattern: -2)
    guard let connection = dlsym(everywhere, "CGSMainConnectionID"), let set = dlsym(everywhere, "CGSSetConnectionProperty") else { return }
    let id = unsafeBitCast(connection, to: Connection.self)()
    _ = unsafeBitCast(set, to: SetProperty.self)(id, id, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
}

/// Gives the pointer to `takes` first: the hidden title bar would otherwise keep a press at the top edge for itself.
final class PointerPanel: NSPanel {
    var takes: (NSEvent) -> Bool = { _ in false }
    override func sendEvent(_ event: NSEvent) { if !takes(event) { super.sendEvent(event) } }
}

private final class CaptionsHost: NSHostingView<CaptionsView> {
    /// Otherwise the system itself moves the window by the strip of the title bar, and the top edge cannot be pulled.
    override var mouseDownCanMoveWindow: Bool { false }
}

/// What the subtitles know about their window.
@MainActor @Observable final class CaptionWindow {
    fileprivate(set) var layout: CaptionLayout
    fileprivate(set) var hasPointer = false
    fileprivate(set) var isPointerOnIcon = false
    /// The buttons of a message, from the top left corner of the window.
    @ObservationIgnored var buttons = CGRect.null
    fileprivate(set) var edge: WindowEdge?
    fileprivate(set) var isStretched = false
    fileprivate(set) var isAtLimit = false
    /// How far the user has scrolled back to words that left through the top.
    private(set) var back: CGFloat = 0
    @ObservationIgnored private var hidden: CGFloat = 0

    init(layout: CaptionLayout) { self.layout = layout }

    fileprivate func scroll(by distance: CGFloat) { move(to: back + distance) }
    fileprivate func returnToEnd() { move(to: 0) }

    /// `height`: of the words above the top edge. New words below do not move the ones the user has scrolled back to.
    func reach(_ height: CGFloat, grownBy growth: CGFloat) {
        hidden = height
        move(to: back > 0 ? back + max(0, growth) : 0)
    }

    private func move(to place: CGFloat) {
        let place = min(max(0, place), max(0, hidden))
        if place != back { back = place }
    }
}

/// The subtitle window: above every app, also a full-screen one, and it never takes the keyboard. Only the user changes its size.
@MainActor final class CaptionPanel: NSObject, NSWindowDelegate {
    private let session: Session, window: CaptionWindow
    private var isShown = false
    private var stretchedFrom = NSRect.zero, grabbed: (edge: WindowEdge, at: NSPoint)?
    /// Where the user holds the window, from its bottom left corner.
    private var carried: NSPoint?
    /// Where the pointer is on the screen. A test puts its own in.
    var pointer: () -> NSPoint = { NSEvent.mouseLocation }
    let panel = PointerPanel(contentRect: NSRect(x: 0, y: 0, width: 760, height: 190),
                                     styleMask: [.titled, .fullSizeContentView, .resizable, .nonactivatingPanel], backing: .buffered, defer: true)

    init(session: Session) {
        self.session = session
        window = CaptionWindow(layout: session.captionLayout)
        super.init()
        panel.title = String(localized: "Titron Subtitles")
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { panel.standardWindowButton(button)?.isHidden = true }
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.sharingType = UserDefaults.standard.bool(forKey: "captured") ? .readOnly : .none
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.alphaValue = 0
        panel.delegate = self
        let view = CaptionsHost(rootView: CaptionsView(session: session, window: window))
        // SwiftUI's own hover does not promise to work in a window of an app that is not active.
        view.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        view.safeAreaRegions = []  // No room for the hidden title bar.
        // Not the content view itself: SwiftUI then removes the size limits of the window.
        view.autoresizingMask = [.width, .height]
        view.frame = panel.contentView!.bounds
        panel.contentView!.addSubview(view)
        allowCursorInBackground()
        panel.takes = { [weak self] in self?.takes($0) ?? false }
        place()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.returnToScreen() }
        }
        Task { for await visible in Observations({ session.showsCaptions }) { show(visible) } }
        Task { for await layout in Observations({ session.captionLayout }) { change(to: layout) } }
    }

    private func show(_ visible: Bool) {
        guard visible != isShown else { return }  // The same value comes with every word.
        isShown = visible
        if visible {
            returnToScreen()
            panel.orderFrontRegardless()
        }
        fade(to: visible ? 1 : 0, in: visible ? 0.15 : 0.4) {
            // A newer call may have started its own animation by now.
            if !self.isShown {
                self.panel.orderOut(nil)
                self.lookForPointer()
            }
        }
    }

    private func fade(to alpha: CGFloat, in seconds: Double, then done: @escaping @MainActor () -> Void = {}) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = seconds
            panel.animator().alphaValue = alpha
        } completionHandler: { MainActor.assumeIsolated(done) }
    }

    // MARK: Size and place

    private func change(to layout: CaptionLayout) {
        guard layout != window.layout else { return }
        let turn = { [self] in
            window.layout = session.captionLayout  // It may have changed again while the window faded.
            place()
        }
        guard isShown, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return turn() }
        fade(to: 0, in: 0.12) { [self] in
            turn()
            if isShown { fade(to: 1, in: 0.12) }
        }
    }

    private func place() {
        let layout = window.layout, saved = UserDefaults.standard.string(forKey: "frame-\(layout.rawValue)").map(NSRectFromString)
        window.returnToEnd()
        guard let main = NSScreen.main?.visibleFrame else { return }
        let screen = saved.flatMap { saved in NSScreen.screens.map(\.visibleFrame).first { $0.intersects(saved) } } ?? main
        panel.contentMaxSize = NSSize(width: layout.largest.width, height: min(layout.largest.height, screen.height))
        panel.contentMinSize = layout.smallest
        panel.delegate = nil  // Only a place chosen by the user is saved.
        panel.setFrame(layout.fit(saved ?? layout.firstFrame(on: screen), on: screen), display: true)
        panel.delegate = self
        lookForPointer()
    }

    /// Its display may have been unplugged, also while the window was hidden.
    private func returnToScreen() {
        if !NSScreen.screens.contains(where: { $0.frame.intersects(panel.frame) }) { place() }
    }

    private func save() { UserDefaults.standard.set(NSStringFromRect(panel.frame), forKey: "frame-\(window.layout.rawValue)") }

    func windowDidMove(_ notification: Notification) {
        if !window.isStretched { save() }
    }

    /// The system's own edge is a few points wide, and right behind it a pull would move the window.
    private func takes(_ event: NSEvent) -> Bool {
        switch event.type {
        case .leftMouseDown where !event.modifierFlags.contains(.control):
            release()  // The end of the last pull may have been lost.
            carried = nil
            guard let edge = edge(under: event) else {
                if isOnControl(event) { return false }
                NSCursor.closedHand.set()
                // Not `performDrag` or `WindowDragGesture`: macOS 27.3 refuses to drag this window, "no client initiated window drag trait gesture".
                carried = NSPoint(x: pointer().x - panel.frame.minX, y: pointer().y - panel.frame.minY)
                return true
            }
            grab(edge, at: pointer())  // On the screen: a place in the window shifts when its left or bottom edge moves.
        case .leftMouseDragged where grabbed != nil: pull(to: pointer())
        case .leftMouseDragged:
            guard let carried else { return false }
            panel.setFrameOrigin(NSPoint(x: pointer().x - carried.x, y: pointer().y - carried.y))
        case .leftMouseUp where grabbed != nil: release()
        case .scrollWheel where window.hasPointer:  // The movement by inertia goes on after the pointer has left.
            window.scroll(by: event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 16))
        case .leftMouseUp:
            mouseMoved(event)  // The hand opens.
            return false
        default: return false
        }
        return true
    }

    private func edge(under event: NSEvent) -> WindowEdge? {
        isOnIcon(event) ? nil : WindowEdge(near: event.locationInWindow, in: panel.frame.size)
    }

    private func isOnIcon(_ event: NSEvent) -> Bool {
        hypot(event.locationInWindow.x - panel.frame.width + 20, event.locationInWindow.y - panel.frame.height + 20) <= 14
    }

    private func isOnControl(_ event: NSEvent) -> Bool {
        isOnIcon(event) || window.buttons.contains(CGPoint(x: event.locationInWindow.x, y: panel.frame.height - event.locationInWindow.y))
    }

    private func grab(_ edge: WindowEdge, at point: NSPoint) {
        grabbed = (edge, point)
        window.edge = edge
        windowWillStartLiveResize(Notification(name: NSWindow.willStartLiveResizeNotification))
    }

    func pull(to point: NSPoint) {
        guard let (edge, start) = grabbed else { return }
        let low = panel.contentMinSize, high = panel.contentMaxSize
        var frame = stretchedFrom
        frame.size.width = min(max(frame.width + CGFloat(edge.x) * (point.x - start.x), low.width), high.width)
        frame.size.height = min(max(frame.height + CGFloat(edge.y) * (point.y - start.y), low.height), high.height)
        if edge.x < 0 { frame.origin.x = stretchedFrom.maxX - frame.width }
        if edge.y < 0 { frame.origin.y = stretchedFrom.maxY - frame.height }
        panel.setFrame(frame, display: true)
    }

    private func release() {
        guard grabbed != nil else { return }
        grabbed = nil
        windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification))
    }

    func windowWillStartLiveResize(_ notification: Notification) {
        stretchedFrom = panel.frame
        window.isStretched = true
    }

    func windowDidResize(_ notification: Notification) {
        guard window.isStretched else { return }
        let size = panel.frame.size, low = panel.contentMinSize, high = panel.contentMaxSize
        if let edge = WindowEdge(from: stretchedFrom, to: panel.frame), edge != window.edge, window.edge?.isCorner != true { window.edge = edge }
        let edge = window.edge, atLimit = edge?.x != 0 && (size.width <= low.width || size.width >= high.width) || edge?.y != 0 && (size.height <= low.height || size.height >= high.height)
        if atLimit != window.isAtLimit { window.isAtLimit = atLimit }
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard window.isStretched, grabbed == nil else { return }
        (window.isStretched, window.isAtLimit, window.edge) = (false, false, nil)
        save()
    }

    // MARK: Pointer, from the tracking area

    @objc func mouseEntered(_ event: NSEvent) { mouseMoved(event) }

    @objc func mouseMoved(_ event: NSEvent) {
        guard !window.isStretched else { return }
        carried = nil
        let edge = edge(under: event), onIcon = isOnIcon(event)
        if edge != window.edge { window.edge = edge }
        if onIcon != window.isPointerOnIcon { window.isPointerOnIcon = onIcon }
        if !window.hasPointer { window.hasPointer = true }
        (edge?.cursor ?? (isOnControl(event) ? .arrow : .openHand)).set()
    }

    @objc func mouseExited(_ event: NSEvent) { forgetPointer() }

    /// The window appears, hides and moves also under a still pointer.
    private func lookForPointer() {
        if window.hasPointer, !isShown || !panel.frame.contains(NSEvent.mouseLocation) { forgetPointer() }
    }

    private func forgetPointer() {
        (window.hasPointer, window.isPointerOnIcon) = (false, false)
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeOut(duration: 0.2)) { window.returnToEnd() }
        if !window.isStretched { window.edge = nil }
        NSCursor.arrow.set()
    }
}
