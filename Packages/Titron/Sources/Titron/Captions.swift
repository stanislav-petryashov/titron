import TitronCore
import SwiftUI

enum TextSize: String, CaseIterable {
    case small, normal, large

    var title: LocalizedStringKey { switch self { case .small: "Small"; case .normal: "Medium"; case .large: "Large" } }
    var russian: (size: CGFloat, line: CGFloat) { switch self { case .small: (20, 27); case .normal: (24, 32); case .large: (30, 40) } }
    var message: (title: CGFloat, detail: CGFloat) { switch self { case .small: (14, 12); case .normal: (15, 13); case .large: (19, 16) } }
    var english: (size: CGFloat, line: CGFloat) { switch self { case .small: (14, 19); case .normal: (16, 22); case .large: (20, 26) } }
}

/// The window is dark in both themes: what lies under it does not follow the theme.
private struct Tones {
    var text = Color.white, past = color(0xC8D1DC), soft = color(0xA3AEBC), original = color(0x9CCEF2), pastOriginal = color(0x8CB7D8), background = color(0x121820).opacity(0.96)

    init(increasedContrast: Bool, opaque: Bool) {
        if opaque { background = Self.color(0x121820) }
        if increasedContrast { (past, soft, original, pastOriginal, background) = (Self.color(0xE1E6EC), Self.color(0xC8D1DC), Self.color(0xB9DDF8), Self.color(0xB9DDF8), .black) }
    }
    static func color(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// The menu stands outside the view that follows the words: SwiftUI makes all items of an open menu anew with every update of the view that has it.
struct CaptionsView: View {
    let session: Session, window: CaptionWindow

    var body: some View { Captions(session: session, window: window).contextMenu { MenuContent(session: session) } }
}

private struct Captions: View {
    let session: Session, window: CaptionWindow
    @AppStorage("showsOriginal") private var showsOriginal = true
    @AppStorage("textSize") private var size = TextSize.normal
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var opaque
    /// The icon stands in the middle of the right margin, so the text never runs under it.
    private let margin = EdgeInsets(top: 0, leading: 24, bottom: 20, trailing: 40)

    var body: some View {
        let tones = Tones(increasedContrast: contrast == .increased, opaque: opaque), isColumn = window.layout == .column
        content(tones, isColumn)
            .frame(maxWidth: isColumn ? .infinity : size.russian.size * 34, alignment: .leading)  // A line the eye can follow, also in the widest bar.
            .padding(margin)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isColumn ? .bottomLeading : .bottom)
            .background(tones.background)
            .overlay(alignment: .topTrailing) { LayoutButton(session: session, window: window) }
            .overlay { if let edge = window.edge { StretchHandle(edge: edge, isStretched: window.isStretched, isAtLimit: window.isAtLimit) } }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Titron Subtitles")
    }

    @ViewBuilder private func content(_ tones: Tones, _ isColumn: Bool) -> some View {
        if let message = session.message {
            MessageView(session: session, window: window, message: message, size: size.message, tones: tones)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                RussianColumn(window: window, phrases: session.phrases.filter { !$0.russian.isEmpty }, terms: session.keptTerms, speakers: session.speakers, size: size, tones: tones, gap: isColumn ? 20 : 12, showsOriginals: isColumn && showsOriginal, showsSpeakers: session.tellsVoices)
                .id(window.layout)
                if !isColumn, showsOriginal, let last = session.phrases.last { EnglishStrip(text: last.english, size: size).foregroundStyle(tones.original).id(last.id) }
            }
        }
    }
}

/// Phrases one under another, the current one at the bottom. The column hangs from its top, so a new line appears below the edge
/// and the whole column rises by it: words already read never jump.
private struct RussianColumn: View {
    let window: CaptionWindow, phrases: [Phrase], terms: Terms, speakers: [Int: Transcript.Speaker], size: TextSize, tones: Tones, gap: CGFloat, showsOriginals: Bool, showsSpeakers: Bool
    /// Height each phrase takes. The current one never gets lower: its empty last line waits for the next words.
    @State private var heights: [Int: CGFloat] = [:]
    @State private var texts: [Int: CGFloat] = [:]
    @State private var originals: [Int: CGFloat] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var total: CGFloat {
        var sum = -gap
        for phrase in phrases {
            guard let height = heights[phrase.id] else { continue }
            sum += height + gap
            if showsOriginals { sum += 4 + (originals[phrase.id] ?? size.english.line * 2) }
        }
        return max(0, sum)
    }

    var body: some View {
        GeometryReader { area in
            VStack(alignment: .leading, spacing: gap) {
                ForEach(phrases) { phrase in
                    VStack(alignment: .leading, spacing: 4) {
                        russian(phrase)
                        if showsOriginals { original(phrase) }
                    }
                    .background(alignment: .leading) {
                        // While one person speaks, the line goes on through the gap: it reaches under the round end of the line above.
                        if showsSpeakers {
                            VoiceLine(speaker: speakers[phrase.id]).padding(.bottom, 4).padding(.top, goesOn(phrase) ? -gap - 8 : 4).offset(x: -12)
                        }
                    }
                }
            }
            .transaction(value: [heights, originals]) { $0.animation = nil }  // Only the whole column moves: a line that slid down alone would lie under the new one.
            .offset(y: area.size.height - total + window.back)
            .onChange(of: total - area.size.height) { old, new in window.reach(new, grownBy: new - old) }
        }
        .mask { VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 16); Color.black }.padding(.leading, -24) }  // The lines stand in the margin.
    }

    private func goesOn(_ phrase: Phrase) -> Bool {
        guard let index = phrases.firstIndex(where: { $0.id == phrase.id }), index > 0, let speaker = speakers[phrase.id] else { return false }
        return speakers[phrases[index - 1].id] == speaker
    }

    private func russian(_ phrase: Phrase) -> some View {
        Text(text(phrase))
            .font(.system(size: size.russian.size, weight: .medium))
            .tracking(0.2)  // Light text on a dark ground looks denser than it is.
            .lineHeight(.exact(points: size.russian.line))
            .contentTransition(.identity)  // A fade draws the old and the new words over each other.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGSize.self, of: \.size) { measure(phrase.id, from: $0, to: $1) }
            .frame(minHeight: heights[phrase.id], alignment: .top)
    }

    private func original(_ phrase: Phrase) -> some View {
        let isCurrent = phrase.id == phrases.last?.id
        return EnglishStrip(text: phrase.english, size: size, isWhole: !isCurrent)
            .foregroundStyle(isCurrent ? tones.original : tones.pastOriginal)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { originals[phrase.id] = height }
            }
    }

    private func measure(_ id: Int, from old: CGSize, to new: CGSize) {
        texts[id] = new.height
        guard id == phrases.last?.id, old.width == new.width else { return heights[id] = new.height }
        let before = heights[id]
        if let before, new.height <= before { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            if before == nil { heights = texts.filter { item in phrases.contains { $0.id == item.key } } }
            heights[id] = new.height
        }
    }

    private func text(_ phrase: Phrase) -> AttributedString {
        let words = phrase.russian.split(separator: " "), isCurrent = phrase.id == phrases.last?.id, settled = isCurrent ? phrase.settled : words.count
        let all = words.joined(separator: " "), end = all.index(all.startIndex, offsetBy: words.prefix(settled).joined(separator: " ").count)
        var text = AttributedString(all)
        text.foregroundColor = tones.soft
        if let head = Range(all.startIndex..<end, in: text) { text[head].foregroundColor = isCurrent ? tones.text : tones.past }
        for (term, _) in terms.find(in: all, isRussian: true) {
            guard let range = Range(term, in: text) else { continue }
            text[range].font = .system(size: size.russian.size, weight: .bold)
            if term.upperBound <= end { text[range].foregroundColor = tones.text }
        }
        return text
    }
}

/// In the free margin left of a phrase, so the text never moves. One colour for a phrase, grey until the voice is known.
private struct VoiceLine: View {
    let speaker: Transcript.Speaker?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Away from the blue of the English. Each has at least 7:1 on the ground of the window.
    private static let colors: [Color] = [0xF0A030, 0x35C9A0, 0xE08BC0, 0xE6D75A, 0xB49CF5, 0xF58A78, 0x9BD14B, 0xD9DEE5].map(Tones.color)

    var body: some View {
        Capsule().fill(speaker.map { Self.colors[($0.number - 1) % Self.colors.count] } ?? .white.opacity(0.22))
            .frame(width: 3)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: speaker)
            .accessibilityElement()
            .accessibilityLabel(speaker?.label ?? "")
            .accessibilityHidden(speaker == nil)
    }
}

/// Exactly two lines, so the English never moves the Russian. A longer phrase shows its last two. `isWhole`: all its lines, for a phrase that is over.
private struct EnglishStrip: View {
    let text: String, size: TextSize
    var isWhole = false
    @State private var height: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let strip = size.english.line * 2
        Text(text)
            .font(.system(size: size.english.size, weight: .medium))
            .lineHeight(.exact(points: size.english.line))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { new in withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { height = new } }
            .offset(y: isWhole ? 0 : min(0, strip - height))
            .frame(height: isWhole ? nil : strip, alignment: .top)
            .clipped()
    }
}

private struct MessageView: View {
    let session: Session, window: CaptionWindow, message: Session.Message, size: (title: CGFloat, detail: CGFloat), tones: Tones
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if message.isAboutSound {
                sources
                let isBar = window.layout == .bar
                (isBar ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))) { more }
                    .padding(.leading, 46)
                    .padding(.top, 6)
            } else {
                HStack(spacing: 8) {
                    if session.state == .loading { ProgressView().controlSize(.small) }
                    Text(message.title).font(.system(size: size.title, weight: .semibold)).foregroundStyle(tones.text)
                }
                more
            }
        }
        .fixedSize(horizontal: false, vertical: true)  // The window takes its height from the message, not the other way round.
        .onChange(of: message, initial: true) {
            if message.opensSettings || message.retries { AccessibilityNotification.Announcement("\(message.title). \(message.detail)").post() }
        }
    }

    /// Where the sound comes from and where it does not: people start to talk to the window.
    private var sources: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
            GridRow {
                Image(systemName: "speaker.wave.3.fill", variableValue: session.loudness)
                    .symbolEffect(.variableColor.iterative, options: .repeat(.continuous), isActive: message.isWaiting && !reduceMotion)
                    .frame(width: 34, alignment: .leading)
                    .accessibilityHidden(true)
                Text(message.title).font(.system(size: size.title, weight: .semibold))
            }
            .foregroundStyle(tones.text)
            GridRow {
                Image(systemName: "mic.slash.fill").frame(width: 34).accessibilityHidden(true)
                Text("Your voice is not translated").font(.system(size: size.title))
            }
            .foregroundStyle(tones.soft)
        }
        .font(.system(size: 20))
    }

    @ViewBuilder private var more: some View {
        if !message.detail.isEmpty { Text(message.detail).font(.system(size: size.detail)).foregroundStyle(tones.soft) }
        if message.opensSettings || message.retries {
            HStack {
                if message.opensSettings { Button("Open Settings") { session.openPrivacySettings() } }
                if message.retries { Button("Try Again", action: session.start) }
            }
            .buttonStyle(.bordered)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { window.buttons = $0 }
            .onDisappear { window.buttons = .null }
            .padding(.top, message.isAboutSound ? 0 : 8)
        }
    }
}

/// A screen with the subtitles at the bottom (0) or at the right (1). Drawn on an 18 pt field; the inner part travels when the value changes.
struct LayoutIcon: Shape {
    var column: CGFloat, line: CGFloat
    var animatableData: CGFloat { get { column } set { column = newValue } }

    init(_ layout: CaptionLayout, line: CGFloat = 1) { (column, self.line) = (layout == .bar ? 0 : 1, line) }

    func path(in rect: CGRect) -> Path {
        let between = { (bar: CGFloat, side: CGFloat) in bar + (side - bar) * column }
        var path = Path(roundedRect: CGRect(x: 1.5, y: 3.5, width: 15, height: 11), cornerRadius: 3).strokedPath(StrokeStyle(lineWidth: line))
        path.addRoundedRect(in: CGRect(x: between(4, 11), y: between(9, 6), width: between(10, 3), height: between(3, 6)), cornerSize: CGSize(width: 1, height: 1))
        return path
    }

    var image: NSImage { menuImage { NSBezierPath(cgPath: path(in: CGRect(x: 0, y: 0, width: 18, height: 18)).cgPath).fill() } }
}

/// Shows the view the window turns to. Seen only under the pointer, and not while the window is stretched.
private struct LayoutButton: View {
    let session: Session, window: CaptionWindow
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isSeen = window.hasPointer && !window.isStretched, title: LocalizedStringKey = window.layout == .bar ? "Show as Column" : "Show as Bar"
        Button(title) { session.captionLayout = window.layout.other }
            .buttonStyle(Style(icon: LayoutIcon(window.layout.other, line: contrast == .increased ? 1.5 : 1), isSeen: isSeen, isLit: window.isPointerOnIcon, isStrong: contrast == .increased))
            .animation(reduceMotion ? nil : .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.26), value: window.layout)
            .animation(isSeen ? .easeOut(duration: 0.15) : .easeOut(duration: 0.15).delay(window.isStretched ? 0 : 0.6), value: isSeen)
            .accessibilityLabel(title)  // No `help`: a tooltip is a window of its own, and the other side sees it when the screen is shared.
    }

    private struct Style: ButtonStyle {
        let icon: LayoutIcon, isSeen: Bool, isLit: Bool, isStrong: Bool

        func makeBody(configuration: Configuration) -> some View {
            icon.fill(.white.opacity(isLit || isStrong ? 1 : 0.7))
                .frame(width: 18, height: 18)
                .padding(4)
                .background(.white.opacity(configuration.isPressed ? 0.26 : isLit ? 0.14 : 0), in: .circle)
                .padding(1)
                .contentShape(.circle)
                .padding(6)  // The middle of the icon is 20 pt from the top and from the side.
                .opacity(isSeen ? 1 : 0)
        }
    }
}

/// A short handle on the edge that can be pulled. At the smallest and the largest size it takes the whole edge.
private struct StretchHandle: View {
    let edge: WindowEdge, isStretched: Bool, isAtLimit: Bool
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { area in
            let side = edge.x == 0 ? area.size.width : area.size.height, length = isAtLimit ? side - 44 : isStretched ? 56 : 36
            Group {
                if edge.isCorner {
                    Corner(tail: isAtLimit ? 18 : isStretched ? 8 : 4).stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .frame(width: 32, height: 32)
                        .scaleEffect(x: CGFloat(edge.x), y: CGFloat(-edge.y))
                } else {
                    Capsule().fill(.white).frame(width: edge.x == 0 ? length : 3, height: edge.x == 0 ? 3 : length)
                }
            }
            .padding(edge.isCorner ? 6.5 : 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: edge.x < 0 ? .leading : edge.x > 0 ? .trailing : .center, vertical: edge.y < 0 ? .bottom : edge.y > 0 ? .top : .center))
        }
        .opacity(isStretched || contrast == .increased ? 0.95 : 0.5)
        .animation(reduceMotion ? nil : .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.18), value: [isStretched, isAtLimit])
        .transition(.opacity.animation(.easeOut(duration: 0.2)))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The bottom right corner of a 32 pt field.
    private struct Corner: Shape {
        var tail: CGFloat
        var animatableData: CGFloat { get { tail } set { tail = newValue } }

        func path(in rect: CGRect) -> Path {
            let radius: CGFloat = 10
            var path = Path()
            path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - radius - tail))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
            path.addArc(center: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius), radius: radius, startAngle: .zero, endAngle: .degrees(90), clockwise: false)
            path.addLine(to: CGPoint(x: rect.maxX - radius - tail, y: rect.maxY))
            return path
        }
    }
}
