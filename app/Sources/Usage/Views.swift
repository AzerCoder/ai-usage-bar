import AppKit
import SwiftUI

// MARK: building blocks

struct UsageBar: View {
    var used: Double
    var height: CGFloat = 6
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(Severity(used).gradient)
                    .frame(width: max(used > 0.5 ? height : 0, g.size.width * min(max(used, 0), 100) / 100))
                    .shadow(color: Severity(used).color.opacity(0.5), radius: 4)   // soft glow
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: used)
    }
}

/// label · bar · percent · reset time
struct LimitRow: View {
    var label: String
    var window: Window?
    var barHeight: CGFloat = 5
    var pctWidth: CGFloat = 32
    var resetWidth: CGFloat = 56

    var body: some View {
        HStack(spacing: 8) {
            Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.fg2).frame(width: 34, alignment: .leading)
            UsageBar(used: window?.used ?? 0, height: barHeight)
            Text(window.map { "\(Int($0.used.rounded()))%" } ?? "–")
                .font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                .frame(width: pctWidth, alignment: .trailing)
            Text((window?.used ?? 0) < 0.5 ? "—" : Fmt.reset(window?.resets))
                .font(.system(size: 11)).monospacedDigit().foregroundStyle(Theme.fg2)
                .lineLimit(1).minimumScaleFactor(0.85)
                .frame(width: resetWidth, alignment: .trailing)
        }
        .frame(height: 16)
    }
}

/// Rounded card surface shared by every block in the popover and the details window.
struct CardSurface: ViewModifier {
    var quiet = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
        content
            .background(shape.fill(quiet ? Theme.cardQuiet : Theme.card))
            .overlay(shape.strokeBorder(Theme.cardStroke, lineWidth: 0.75))
            .clipShape(shape)
    }
}

extension View {
    func cardSurface(quiet: Bool = false) -> some View { modifier(CardSurface(quiet: quiet)) }
}

/// The installed app's own icon (Claude, Antigravity), read at runtime so the repo ships no brand artwork.
/// Falls back to a tinted glyph when the app isn't installed.
struct ProductIcon: View {
    enum Product { case claude, agy }
    var product: Product
    var size: CGFloat = 20

    private static let claudeImage = appIcon("com.anthropic.claudefordesktop")
    private static let agyImage = appIcon("com.google.antigravity")

    private static func appIcon(_ bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    var body: some View {
        let image = product == .claude ? Self.claudeImage : Self.agyImage
        if let image {
            Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        } else {
            Image(systemName: product == .claude ? "sparkle" : "chevron.up")
                .font(.system(size: size * 0.5, weight: .heavy)).foregroundStyle(.white)
                .frame(width: size * 0.82, height: size * 0.82)
                .background(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(product == .claude ? Theme.claude : Theme.agy))
                .frame(width: size, height: size)
        }
    }
}

/// Section title with the product's icon and an optional note on the right.
struct SectionHeader: View {
    var title: String
    var product: ProductIcon.Product
    var note: String? = nil
    var top: CGFloat = 6

    var body: some View {
        HStack(spacing: 6) {
            ProductIcon(product: product, size: 18)
            Text(title).font(.system(size: 12, weight: .semibold))
            Spacer(minLength: 0)
            if let note {
                Text(note).font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.fg2)
                    .padding(.horizontal, 7).frame(height: 18)
                    .background(Capsule().fill(Theme.softFill))
            }
        }
        .padding(.leading, 2).padding(.trailing, 4).padding(.top, top).padding(.bottom, 6)
    }
}

// MARK: header, alert

struct HeaderView: View {
    @EnvironmentObject var store: UsageStore
    var title = "Usage"

    /// The app's own icon from the bundle (nil when run outside Usage.app, e.g. `swift run`).
    private static let appIcon: NSImage? = Bundle.main.url(forResource: "AppIcon", withExtension: "icns").flatMap(NSImage.init(contentsOf:))

    @ViewBuilder private var badge: some View {
        if let icon = Self.appIcon {
            // The squircle fills ~80% of an icon's canvas: draw it larger and give back the margin,
            // so the visible tile is 28 pt like the fallback.
            Image(nsImage: icon).resizable().interpolation(.high)
                .frame(width: 35, height: 35).padding(-3.5)
        } else {
            fallbackBadge
        }
    }

    private var fallbackBadge: some View {
        Image(systemName: "gauge.with.dots.needle.33percent")
            .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Severity.calm.gradient))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
    }

    var body: some View {
        HStack(spacing: 9) {
            badge
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: 15, weight: .bold)).tracking(-0.3).frame(height: 19)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(store.isRefreshing ? "refreshing…" : Fmt.ago(store.updatedAt))
                        .font(.system(size: 11)).foregroundStyle(Theme.fg2).frame(height: 14)
                }
            }
            Spacer()
            RefreshButton()
        }
        .padding(.horizontal, 2).padding(.top, 12).padding(.bottom, 6)
    }
}

/// Round refresh button. Only the glyph turns; the circle behind it stays still.
struct RefreshButton: View {
    @EnvironmentObject var store: UsageStore
    @State private var hover = false

    var body: some View {
        Button {
            guard !store.isRefreshing else { return }
            store.refresh(force: true)
        } label: {
            // Spins only while a refresh runs; stops dead when it ends.
            TimelineView(.animation(paused: !store.isRefreshing)) { ctx in
                let turn = store.isRefreshing ? ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9 * 360 : 0
                RefreshGlyph(spinning: store.isRefreshing)
                    .foregroundStyle(hover ? .primary : Theme.fg2)
                    .rotationEffect(.degrees(turn - 40))   // -40°: the arrowhead sits at 12 o'clock, gap at the upper right
            }
            .frame(width: 28, height: 28)
            .background(Circle().fill(hover ? Theme.press : Theme.softFill))
            .contentShape(Circle())
        }
        .buttonStyle(.plain).help("Refresh").onHover { hover = $0 }
    }
}

/// An open ring with a small arrowhead; while refreshing, a plain arc with a fading tail.
/// Both are drawn around the exact centre, so turning them never wobbles.
struct RefreshGlyph: View {
    var spinning: Bool
    private static let end = 0.86   // where the ring stops and the arrowhead begins (fraction of a turn)

    var body: some View {
        ZStack {
            if spinning {
                Circle().trim(from: 0, to: 0.72)
                    .stroke(AngularGradient(colors: [Color(nsColor: Theme.hex(0x22D3EE, 0)), Color(nsColor: Theme.hex(0x34D399))],
                                            center: .center, startAngle: .degrees(0), endAngle: .degrees(0.72 * 360)),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round))
            } else {
                Circle().trim(from: 0.1, to: Self.end).stroke(style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                ArrowHead(fraction: Self.end)
            }
        }
        .frame(width: 13, height: 13)
    }
}

/// Filled triangle on a circle's edge at `fraction` of a turn, pointing clockwise along it.
struct ArrowHead: Shape {
    var fraction: Double

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let a = fraction * 2 * .pi                      // SwiftUI is y-down: growing angles run clockwise
        let n = CGPoint(x: cos(a), y: sin(a))           // outward
        let t = CGPoint(x: -sin(a), y: cos(a))          // clockwise tangent
        let p = CGPoint(x: rect.midX + r * n.x, y: rect.midY + r * n.y)
        let length = r * 0.7, half = r * 0.45
        var path = Path()
        path.move(to: CGPoint(x: p.x + t.x * length, y: p.y + t.y * length))
        path.addLine(to: CGPoint(x: p.x + n.x * half, y: p.y + n.y * half))
        path.addLine(to: CGPoint(x: p.x - n.x * half, y: p.y - n.y * half))
        path.closeSubpath()
        return path
    }
}

struct AlertStrip: View {
    var text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.orange)
                .frame(width: 14)
            Text(text).font(.system(size: 12, weight: .medium)).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).frame(height: 38)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous).fill(Theme.alertFill))
        .padding(.bottom, 4)
    }
}

// MARK: Claude

struct ClaudeCard: View {
    var account: ClaudeAccount
    private var quiet: Bool { account.quiet }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(account.name)
                    .font(.system(size: quiet ? 12 : 13, weight: quiet ? .medium : .semibold)).tracking(0.2)
                    .foregroundStyle(quiet ? Theme.fg2 : .primary)
                if !account.tag.isEmpty { Text(account.tag).font(.system(size: 11)).foregroundStyle(Theme.fg2) }
            }
            .frame(height: 18)
            VStack(spacing: 6) {
                LimitRow(label: "5h", window: account.five, barHeight: quiet ? 4 : 5)
                LimitRow(label: "Week", window: account.week, barHeight: quiet ? 4 : 5)
            }
            .padding(.top, 8)
            if let e = account.error, account.five == nil {
                Text(e).font(.system(size: 11)).foregroundStyle(Theme.orange).lineLimit(2).padding(.top, 6)
            }
        }
        .padding(quiet ? EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12) : EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(quiet: quiet)
    }
}

// MARK: Agy

/// Compact "title … 4%" over a thin bar, used in the collapsed agy rows.
struct MiniMeter: View {
    var title: String
    var window: Window?

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text(title).font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.fg2).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                Text(window.map { "\(Int($0.used.rounded()))%" } ?? "–")
                    .font(.system(size: 11, weight: .semibold, design: .rounded)).monospacedDigit()
                    .fixedSize()   // the number always shows in full; the title gives way
            }
            UsageBar(used: window?.used ?? 0, height: 5)
        }
        .frame(maxWidth: .infinity)
    }
}

struct AgyRow: View {
    var account: AgyAccount
    var openDetails: () -> Void
    var signIn: () -> Void
    @State private var hover = false

    private var statusText: String? {
        if !account.enabled { return "Off" }
        if account.needsLogin { return "Needs login" }
        return nil
    }

    private var dot: some View {
        Group {
            if !account.enabled {
                Circle().strokeBorder(Theme.dot, lineWidth: 1)
            } else if account.needsLogin {
                Circle().fill(Theme.orange)
            } else {
                Circle().fill(Severity.calm.color).shadow(color: Severity.calm.color.opacity(0.6), radius: 3)
            }
        }
        .frame(width: 7, height: 7)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: openDetails) {
                HStack(spacing: 8) {
                    dot
                    Text(account.id).font(.system(size: 13, weight: .semibold)).frame(width: 38, alignment: .leading)
                    if let t = statusText {
                        Text(t).font(.system(size: 11, weight: .medium))
                            .foregroundStyle(account.needsLogin && account.enabled ? Theme.orange : Theme.fg2)
                        Spacer(minLength: 0)
                    } else {
                        HStack(spacing: 10) {
                            MiniMeter(title: "Gemini", window: account.gemini?.week)
                            // agy only lists the model groups the plan has; don't keep an empty column.
                            if account.claude != nil {
                                MiniMeter(title: "Claude/GPT", window: account.claude?.week)
                            }
                        }
                    }
                    if !account.needsLogin || !account.enabled {
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.fg2.opacity(hover ? 1 : 0.6))
                            .frame(width: 12)
                    }
                }
                .padding(.leading, 12).frame(height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Show details")

            if account.enabled && account.needsLogin {
                Button(action: signIn) {
                    Text("Sign in").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.accentText)
                        .padding(.horizontal, 12).frame(height: 24)
                        .background(Capsule().fill(Theme.accentTint))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.trailing, 12)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
            .fill(hover ? Theme.press.opacity(0.7) : .clear).padding(4))
        .onHover { hover = $0 }
    }
}

struct AgyList: View {
    @EnvironmentObject var store: UsageStore

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(store.agy.enumerated()), id: \.element.id) { i, a in
                if i > 0 { Rectangle().fill(Theme.sep).frame(height: 0.5).padding(.horizontal, 14) }
                AgyRow(account: a, openDetails: { store.showDetails?() }, signIn: { store.signIn(a.id) })
            }
        }
        .cardSurface()
    }
}

extension UsageStore {
    /// "3 of 5 on": agy accounts that are switched on and signed in.
    var agyNote: String {
        let on = agy.filter { $0.enabled && !$0.needsLogin }.count
        return "\(on) of \(agy.count) on"
    }
}

// MARK: footer menu

struct FooterView: View {
    @EnvironmentObject var store: UsageStore
    @State private var hover = false
    @State private var detailsHover = false

    var body: some View {
        HStack {
            Button { store.showDetails?() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chart.bar.xaxis").font(.system(size: 11, weight: .semibold))
                    Text("Details").font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Theme.accentText)
                .padding(.horizontal, 12).frame(height: 26)
                .background(Capsule().fill(Theme.accentTint.opacity(detailsHover ? 1.6 : 1)))
            }
            .buttonStyle(.plain)
            .onHover { detailsHover = $0 }
            Spacer()
            Menu {
                Button("Show details") { store.showDetails?() }.keyboardShortcut("d", modifiers: .command)
                Button("Refresh now") { store.refresh(force: true) }.keyboardShortcut("r", modifiers: .command)
                Divider()
                Menu("Agy accounts") {
                    ForEach(store.agy) { a in
                        if a.needsLogin {
                            Button("\(a.id)  Sign in…") { store.signIn(a.id) }
                        } else {
                            Toggle(a.id, isOn: Binding(get: { a.enabled }, set: { store.setEnabled(a.id, $0) }))
                        }
                    }
                    Divider()
                    Button("Turn off all") { store.turnOffAll() }
                }
                if !store.claude.isEmpty {
                    Menu("Claude accounts") {
                        ForEach(store.claude) { a in
                            Button(a.error != nil && a.five == nil ? "\(a.name)  Sign in…" : "\(a.name)  Open session") { store.startClaude(a.id) }
                        }
                    }
                }
                Divider()
                Button("Open config…") { store.openConfig() }
                Button("Reload config") { store.reloadConfig() }
                Divider()
                Toggle("Launch at login", isOn: Binding(get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) }))
                Divider()
                Button("Quit Usage") { NSApp.terminate(nil) }.keyboardShortcut("q", modifiers: .command)
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 13, weight: .bold)).foregroundStyle(hover ? .primary : Theme.fg2)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(hover ? Theme.press : Theme.softFill))
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            .onHover { hover = $0 }
        }
        .padding(.horizontal, 14).frame(height: 46)
        .overlay(alignment: .top) { Rectangle().fill(Theme.sep).frame(height: 0.5) }
    }
}

// MARK: popover

struct PopoverView: View {
    @EnvironmentObject var store: UsageStore

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HeaderView()
                if let alert = store.alertText { AlertStrip(text: alert) }
                if !store.claude.isEmpty {
                    SectionHeader(title: "Claude", product: .claude)
                    VStack(spacing: 8) {
                        ForEach(store.claude) { ClaudeCard(account: $0) }
                    }
                }
                if !store.agy.isEmpty {
                    SectionHeader(title: "Agy", product: .agy, note: store.agyNote, top: store.claude.isEmpty ? 6 : 12)
                    AgyList()
                }
            }
            .padding(.horizontal, 12)
            FooterView().padding(.top, 10)
        }
        .frame(width: 300)
        .fixedSize(horizontal: false, vertical: true)   // content keeps its own height; the popover window grows around it
        .onAppear { store.load() }
    }
}

// MARK: details window

/// Full breakdown of every account, opened from the popover.
struct DetailsView: View {
    @EnvironmentObject var store: UsageStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HeaderView(title: "Usage details")
                if let alert = store.alertText { AlertStrip(text: alert) }
                if !store.claude.isEmpty {
                    SectionHeader(title: "Claude", product: .claude)
                    VStack(spacing: 8) {
                        ForEach(store.claude) { ClaudeCard(account: $0) }
                    }
                }
                if !store.agy.isEmpty {
                    SectionHeader(title: "Agy", product: .agy, note: store.agyNote, top: store.claude.isEmpty ? 6 : 12)
                    VStack(spacing: 8) {
                        ForEach(store.agy) { AgyDetailCard(account: $0) }
                    }
                }
            }
            .padding(.horizontal, 18).padding(.bottom, 18)
        }
        .frame(minWidth: 420, idealWidth: 460, minHeight: 420, idealHeight: 720)
        .background(Color(nsColor: Theme.base))
        .onAppear { store.load() }
    }
}

struct AgyDetailCard: View {
    @EnvironmentObject var store: UsageStore
    var account: AgyAccount

    private var state: String {
        if !account.enabled { return "Off" }
        if account.needsLogin { return "Needs login" }
        return "On"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(account.id).font(.system(size: 13, weight: .semibold))
                Text(state).font(.system(size: 11, weight: .medium))
                    .foregroundStyle(account.needsLogin ? Theme.orange : Theme.fg2)
                    .padding(.horizontal, 8).frame(height: 20)
                    .background(Capsule().fill(account.needsLogin ? Theme.alertFill : Theme.softFill))
                Spacer()
                if account.needsLogin {
                    Button("Sign in") { store.signIn(account.id) }.controlSize(.small)
                } else {
                    Toggle("", isOn: Binding(get: { account.enabled }, set: { store.setEnabled(account.id, $0) }))
                        .toggleStyle(.switch).controlSize(.mini).labelsHidden()
                }
            }
            if account.enabled && !account.needsLogin {
                group("Gemini", account.gemini)
                if account.claude != nil { group("Claude & GPT", account.claude) }
            }
            if let e = account.error {
                Text(e).font(.system(size: 11)).foregroundStyle(Theme.orange).lineLimit(2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func group(_ title: String, _ g: AgyGroup?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.fg2).frame(height: 14)
            LimitRow(label: "Week", window: g?.week, resetWidth: 76)
            LimitRow(label: "5h", window: g?.five, resetWidth: 76)
        }
    }
}
