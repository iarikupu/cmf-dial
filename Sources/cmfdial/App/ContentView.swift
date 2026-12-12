import SwiftUI

struct ContentView: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var initialTab: Tab = .overview

    var body: some View {
        let job = engine.preset.id
        HStack(spacing: 0) {
            Sidebar().frame(width: 252)
            Rectangle().fill(Theme.line).frame(width: 1)
            MainColumn(tab: initialTab).padding(22)
        }
        .frame(minWidth: 960, minHeight: 620)
        .background { ZStack { Theme.bg; AmbientGlow() }.ignoresSafeArea() }
        .preferredColorScheme(engine.settings.appearance == "light" ? .light : engine.settings.appearance == "dark" ? .dark : nil)
        .overlay(alignment: .top) { NoticeToast() }
        .environment(\.dialTint, Theme.dial(job))
        .environment(\.dialInk, Theme.ink(job))
        .tint(Theme.dial(job))
        // The whole window glides to the new job's colour (sidebar pick, or switching to an app with its own job).
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.65), value: job)
        .task { engine.start() }
    }
}

/// A wash of the current dial colour behind the main column. Brightens briefly on each turn.
struct AmbientGlow: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let strength = scheme == .dark ? 0.30 : 0.20
            ZStack {
                RadialGradient(colors: [tint.opacity(strength), tint.opacity(0)],
                               center: UnitPoint(x: 0.44, y: 0.48), startRadius: 0, endRadius: max(w, h) * 0.55)
                RadialGradient(colors: [tint.opacity(strength * 0.55), tint.opacity(0)],
                               center: UnitPoint(x: 0.98, y: 0.02), startRadius: 0, endRadius: max(w, h) * 0.35)
            }
            .keyframeAnimator(initialValue: 1.0, trigger: engine.pulse) { c, v in
                c.opacity(reduceMotion ? 1 : v)
            } keyframes: { _ in
                KeyframeTrack { LinearKeyframe(1.45, duration: 0.06); CubicKeyframe(1.0, duration: 0.7) }
            }
        }
        .allowsHitTesting(false)
    }
}

struct NoticeToast: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint
    var body: some View {
        if let n = engine.notice {
            HStack(spacing: 8) {
                Circle().fill(tint).frame(width: 6, height: 6)
                Text(n).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.text)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(.ultraThickMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.line))
            .padding(.top, 14)
            .transition(.dropBlur(-24).combined(with: .scale(scale: 0.92, anchor: .top)))
        }
    }
}

enum Tab: String, CaseIterable, Identifiable {
    case overview = "OVERVIEW", presses = "PRESSES", apps = "APPS", controls = "CONTROLS", settings = "SETTINGS"
    var id: String { rawValue }
}

struct MainColumn: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint
    @Environment(\.dialInk) private var ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab: Tab
    @State private var forward = true
    @Namespace private var tabNS
    init(tab: Tab = .overview) { _tab = State(initialValue: tab) }

    /// New tab slides in from the side you moved towards; the old one leaves the other way.
    private var tabTransition: AnyTransition {
        .asymmetric(insertion: .slideBlur(forward ? 40 : -40, reduceMotion: reduceMotion),
                    removal: .slideBlur(forward ? -40 : 40, reduceMotion: reduceMotion))
    }

    private func select(_ t: Tab) {
        guard t != tab else { return }
        let all = Tab.allCases
        forward = all.firstIndex(of: t)! > all.firstIndex(of: tab)!
        // Let the outgoing view pick up the new direction before it's removed.
        DispatchQueue.main.async {
            withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)) { tab = t }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            StatusHeader()
            StatusStrip()

            if !engine.accessibilityOK { AccessibilityCard().transition(.dropBlur(-16, reduceMotion: reduceMotion)) }
            if engine.connected && engine.dialMode == .off { DialSetupCard().transition(.dropBlur(-16, reduceMotion: reduceMotion)) }

            tabBar

            ZStack {
                switch tab {
                case .overview:
                    HStack(alignment: .top, spacing: 16) {
                        CaseStage()
                        VStack(spacing: 14) {
                            VolumePanel()
                            RecentPanel()
                        }
                        .frame(width: 262)
                    }
                    .transition(tabTransition)
                case .presses:
                    ScrollView { PressesPanel() }
                        .scrollIndicators(.hidden)
                        .transition(tabTransition)
                case .apps:
                    ScrollView { AppsPanel() }
                        .scrollIndicators(.hidden)
                        .transition(tabTransition)
                case .controls:
                    ScrollView { OnBudsPanel() }
                        .scrollIndicators(.hidden)
                        .transition(tabTransition)
                case .settings:
                    ScrollView { VStack(spacing: 14) { ReconnectPanel(); GeneralPanel() } }
                        .scrollIndicators(.hidden)
                        .transition(tabTransition)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .animation(.smooth, value: engine.accessibilityOK)
        .animation(.smooth, value: engine.dialMode)
        .animation(.smooth, value: engine.connected)
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases) { t in
                Button { select(t) } label: {
                    Text(t.rawValue)
                        .font(Theme.mono(10.5))
                        .foregroundStyle(tab == t ? ink : Theme.dim)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background {
                            if tab == t {
                                Capsule().fill(tint)
                                    .shadow(color: tint.opacity(0.45), radius: 8, y: 2)
                                    .matchedGeometryEffect(id: "tab", in: tabNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t.rawValue.capitalized)
                .accessibilityAddTraits(tab == t ? .isSelected : [])
            }
            Spacer()
        }
        .padding(4)
        .background(Theme.surface.opacity(0.8), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.line))
        .fixedSize(horizontal: true, vertical: false)
    }
}

// MARK: - Header + status

struct StatusHeader: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            DotText(text: engine.deviceName, dot: 2.3, gap: 1.2)
            jobChip
            Spacer()
            Text(engine.settings.enabled ? "REMAPPING ON" : "PAUSED")
                .font(Theme.mono(10)).foregroundStyle(Theme.dim)
            Toggle("", isOn: $engine.settings.enabled.animation(.snappy)).labelsHidden().toggleStyle(.switch)
        }
    }

    /// Names the live job next to its colour, so colour is never the only cue.
    private var jobChip: some View {
        HStack(spacing: 6) {
            Image(systemName: engine.preset.symbol).font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint)
                .contentTransition(.symbolEffect(.replace))
            Text(engine.preset.title).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Theme.text)
                .contentTransition(.interpolate)
            if let p = engine.activeProfile {
                Text("in \(p.name)").font(.system(size: 11.5)).foregroundStyle(Theme.dim)
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(tint.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.4), lineWidth: 1))
        .opacity(engine.settings.enabled ? 1 : 0.5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Dial does: \(engine.preset.title)\(engine.activeProfile.map { " in \($0.name)" } ?? "")")
    }
}

/// At-a-glance: what's connected and the battery of each part.
struct StatusStrip: View {
    @EnvironmentObject var engine: DialEngine

    var body: some View {
        HStack(spacing: 0) {
            cell("BUDS", dot: engine.connected ? Theme.good : Theme.alert,
                 value: engine.connected ? "ON" : "OFF", valueColor: engine.connected ? Theme.text : Theme.alert)
            divider
            battery("LEFT", engine.battery.left, engine.battery.leftCharging)
            divider
            battery("RIGHT", engine.battery.right, engine.battery.rightCharging)
            divider
            battery("CASE", engine.battery.caseLevel, engine.battery.caseCharging)
            divider
            cell("SOUND", dot: engine.outputIsBuds ? Theme.good : Theme.dim,
                 value: engine.outputIsBuds ? "BUDS" : "MAC", valueColor: engine.outputIsBuds ? Theme.text : Theme.dim)
            divider
            cell("DIAL", dot: engine.dialMode == .volume ? Theme.good : (engine.dialMode == .off ? Theme.alert : Theme.dim),
                 value: engine.dialMode == .volume ? "ON" : (engine.dialMode == .off ? "OFF" : "--"),
                 valueColor: engine.dialMode == .off ? Theme.alert : Theme.text)
        }
        .padding(.vertical, 10)
        .background(Theme.surface.opacity(0.78), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.line))
        .help(engine.connected ? "Output: \(engine.outputName)" : "Open the case lid or press ⌘R to connect")
    }

    private var divider: some View { Rectangle().fill(Theme.line).frame(width: 1, height: 38) }

    private func cell(_ label: String, dot: Color, value: String, valueColor: Color) -> some View {
        VStack(spacing: 7) {
            DotText(text: value, dot: 2.6, gap: 1.3, color: valueColor)
            HStack(spacing: 5) {
                Circle().fill(dot).frame(width: 5, height: 5)
                DotText(text: label, dot: 1.4, gap: 0.9, color: Theme.dim)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func battery(_ label: String, _ level: Int?, _ charging: Bool) -> some View {
        let connected = engine.connected && level != nil
        let lvl = level ?? 0
        let colour = !connected ? Theme.dim.opacity(0.5) : (lvl < 20 ? Theme.alert : (lvl < 50 ? Theme.caution : Theme.good))
        return VStack(spacing: 7) {
            HStack(spacing: 3) {
                DotText(text: connected ? "\(lvl)%" : "--", dot: 2.6, gap: 1.3,
                        color: connected ? (lvl < 20 ? Theme.alert : Theme.text) : Theme.dim, rolling: true)
                if charging {
                    Image(systemName: "bolt.fill").font(.system(size: 9)).foregroundStyle(Theme.good)
                        .symbolEffect(.pulse, options: .repeating)
                }
            }
            HStack(spacing: 5) {
                // five-dot level gauge
                HStack(spacing: 1.5) {
                    ForEach(0..<5, id: \.self) { i in
                        Circle().fill(connected && lvl > i * 20 ? colour : Theme.dim.opacity(0.25)).frame(width: 3.5, height: 3.5)
                    }
                }
                DotText(text: label, dot: 1.4, gap: 0.9, color: Theme.dim)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label.capitalized) battery \(connected ? "\(lvl) percent" : "unknown")\(charging ? ", charging" : "")")
    }
}

struct AccessibilityCard: View {
    @EnvironmentObject var engine: DialEngine
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "hand.raised").font(.title3).foregroundStyle(Theme.alert)
            VStack(alignment: .leading, spacing: 2) {
                Text("Allow keyboard control").font(.system(size: 13.5, weight: .medium))
                Text("CMF Dial needs Accessibility access to switch apps and press shortcuts for you.")
                    .font(.system(size: 11.5)).foregroundStyle(Theme.dim)
            }
            Spacer()
            Button("Open Settings") { engine.requestAccessibility() }.buttonStyle(.borderedProminent).tint(Theme.alert)
        }
        .padding(10)
        .background(Theme.alert.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.alert.opacity(0.4)))
    }
}

struct DialSetupCard: View {
    @EnvironmentObject var engine: DialEngine
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "dial.medium").font(.title3).foregroundStyle(Theme.alert)
            VStack(alignment: .leading, spacing: 2) {
                Text("Turn on the dial").font(.system(size: 13.5, weight: .medium))
                Text("Dial rotation is set to \"no action\" on your buds. Switch it to Volume so it can report turns.")
                    .font(.system(size: 11.5)).foregroundStyle(Theme.dim)
            }
            Spacer()
            Button(engine.changingDial ? "Setting…" : "Enable") { engine.setDialRotation(volume: true) }
                .buttonStyle(.borderedProminent).tint(Theme.alert).disabled(engine.changingDial)
        }
        .padding(10)
        .background(Theme.alert.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.alert.opacity(0.35)))
    }
}

// MARK: - Case

struct CaseStage: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint
    @State private var upHits = 0
    @State private var downHits = 0

    var body: some View {
        Panel(title: "CASE", trailing: Assets.image("smart-dial") == nil ? AnyView(swatches) : nil) {
            VStack(spacing: 10) {
                if let dial = Assets.image("smart-dial") {
                    ProductStage(dialPhoto: dial, casePhoto: Assets.image("case-buds"))
                        .frame(maxWidth: 440)
                } else {
                    CaseView().scaleEffect(0.74).frame(width: 300, height: 284).frame(maxWidth: .infinity)
                }
                EventPill()
                HStack(spacing: 10) {
                    tryButton(up: false)
                    Text(engine.preset.title).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                        .contentTransition(.interpolate)
                        .frame(minWidth: 110)
                    tryButton(up: true)
                }
            }
        }
        // Light up the button for the direction the dial just turned.
        .onChange(of: engine.angle) { old, new in if new > old { upHits += 1 } else if new < old { downHits += 1 } }
    }

    private var swatches: some View {
        HStack(spacing: 8) {
            ForEach(CaseColour.allCases) { c in
                Circle().fill(c.tray).frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(engine.settings.caseColour == c.rawValue ? Theme.text : Theme.line, lineWidth: 1.5))
                    .onTapGesture { withAnimation(.smooth) { engine.settings.caseColour = c.rawValue } }
                    .help(c.label)
            }
        }
    }

    private func tryButton(up: Bool) -> some View {
        let hits = up ? upHits : downHits
        return Button { engine.trigger(up: up) } label: {
            HStack(spacing: 6) {
                Image(systemName: up ? "arrow.clockwise" : "arrow.counterclockwise").font(.system(size: 12, weight: .bold))
                    .symbolEffect(.bounce, value: hits)
                Text(up ? engine.upTitle : engine.downTitle).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.8)
                    .contentTransition(.interpolate)
            }
            .frame(width: 112, height: 30)
        }
        .buttonStyle(TintButtonStyle())
        .keyframeAnimator(initialValue: 0.0, trigger: hits) { c, v in
            c.overlay(Capsule().strokeBorder(tint.opacity(v), lineWidth: 1 + 1.5 * v).allowsHitTesting(false))
                .shadow(color: tint.opacity(0.7 * v), radius: 10 * v)
                .scaleEffect(1 + 0.05 * v)
        } keyframes: { _ in
            KeyframeTrack { LinearKeyframe(1, duration: 0.05); CubicKeyframe(0, duration: 0.45) }
        }
        .help("Try it without touching the dial")
    }
}

struct BatteryReadout: View {
    let label: String
    let level: Int?
    let charging: Bool
    var body: some View {
        VStack(spacing: 6) {
            DotText(text: level.map { "\($0)" } ?? "--", dot: 3, gap: 1.4, color: level.map { $0 < 20 ? Theme.alert : Theme.text } ?? Theme.dim)
                .overlay(alignment: .topTrailing) {
                    if charging { Image(systemName: "bolt.fill").font(.system(size: 9)).foregroundStyle(Theme.good).offset(x: 12, y: -4) }
                }
            DotText(text: label, dot: 1.6, gap: 1.0, color: Theme.dim)
        }
    }
}

struct EventPill: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint
    @Environment(\.dialInk) private var ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let e = engine.lastEvent {
                HStack(spacing: 10) {
                    Image(systemName: e.press != nil ? "hand.tap.fill" : (e.up ? "arrow.clockwise" : "arrow.counterclockwise"))
                        .font(.system(size: 11, weight: .heavy)).foregroundStyle(ink)
                        .frame(width: 22, height: 22)
                        .background(tint, in: Circle())
                    if let p = e.press {
                        Text(p.uppercased()).font(Theme.mono(10)).foregroundStyle(Theme.dim)
                    }
                    Image(systemName: e.symbol).foregroundStyle(tint)
                    Text(e.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                }
                .padding(.leading, 6).padding(.trailing, 16).padding(.vertical, 6)
                .background(tint.opacity(0.16), in: Capsule())
                .overlay(Capsule().strokeBorder(tint.opacity(0.75), lineWidth: 1.2))
                .shadow(color: tint.opacity(0.35), radius: 12, y: 4)
                .id(e.id)
                // Arrives from the side the dial turned towards; a press pops up from below.
                .transition(.asymmetric(
                    insertion: e.press != nil
                        ? .scale(scale: 0.7).combined(with: .opacity)
                        : .slideBlur(e.up ? 28 : -28, reduceMotion: reduceMotion).combined(with: .scale(scale: 0.9)),
                    removal: .opacity.combined(with: .scale(scale: 0.96))))
            } else {
                Text(engine.settings.enabled ? "Turn the dial on your case" : "Paused")
                    .font(.system(size: 12.5)).foregroundStyle(Theme.dim).transition(.opacity)
            }
        }
        .frame(height: 38)
    }
}

// MARK: - Volume

struct VolumePanel: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint
    private let segments = 16        // the dial moves exactly one segment per tick

    var body: some View {
        Panel(title: "VOLUME") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .bottom) {
                    DotText(text: engine.volume.map { "\(Int(($0 * 100).rounded()))" } ?? "--", dot: 3.6, gap: 1.6, rolling: true)
                    DotText(text: "%", dot: 2.0, gap: 1.0, color: Theme.dim).padding(.bottom, 2)
                    Spacer()
                    HStack(spacing: 8) {
                        roundButton("minus") { engine.nudgeVolume(-1.0 / 16) }
                        roundButton("plus") { engine.nudgeVolume(1.0 / 16) }
                    }
                }
                bar
                footer
            }
        }
    }

    private var bar: some View {
        let level = Int(((engine.volume ?? 0) * Float(segments)).rounded())
        let ghostIdx = engine.ghost.map { Int(($0 * Float(segments)).rounded()) - 1 }
        return HStack(spacing: 3) {
            ForEach(0..<segments, id: \.self) { i in
                let on = i < level
                let isGhost = ghostIdx == i
                // Lit steps ramp up in the dial colour; the "ghost" step a remapped turn reports flashes bright.
                Capsule()
                    .fill(isGhost ? Theme.text : (on ? tint.opacity(0.5 + 0.5 * Double(i + 1) / Double(max(level, 1))) : Theme.surface2))
                    .frame(height: 14)
                    .scaleEffect(y: isGhost ? 1.5 : 1)
                    .shadow(color: isGhost ? tint : .clear, radius: 7)
                    .animation(.spring(response: 0.25, dampingFraction: 0.65), value: isGhost)
                    .animation(.easeOut(duration: 0.18), value: on)
            }
        }
        .frame(height: 22)
    }

    @ViewBuilder private var footer: some View {
        if !engine.outputIsBuds {
            HStack {
                Text("Sound is on \(engine.outputName), not your buds.")
                    .font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(2)
                Spacer(minLength: 6)
                Button("Use buds") { engine.useAsOutput() }.controlSize(.small).buttonStyle(.borderedProminent)
            }
        } else {
            Text(engine.settings.presetID == "volume" ? "Turning the dial changes this level."
                 : "Dial is remapped: the level stays put and each turn flashes a step.")
                .font(.system(size: 11)).foregroundStyle(Theme.dim)
        }
    }

    private func roundButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold)).frame(width: 32, height: 32)
        }
        .buttonStyle(TintButtonStyle(shape: AnyShape(Circle())))
    }
}

// MARK: - Reconnect shortcuts

struct ReconnectPanel: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint

    var body: some View {
        Panel(title: "RECONNECT") {
            VStack(spacing: 8) {
                shortcut("Connect buds", "link", "⌘R", key: "r") { engine.reconnect() }
                shortcut("Play sound on buds", "speaker.wave.2", "⌘O", key: "o") { engine.useAsOutput() }
                shortcut("Switch dial to Volume", "dial.medium", "⌘D", key: "d") { engine.enableDial() }
                shortcut("Refresh from buds", "arrow.clockwise", "⌘⇧R", key: "r", shift: true) { engine.refresh() }
                Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 2)
                auto("When buds reconnect: use them for sound", isOn: $engine.settings.autoOutput)
                auto("When buds reconnect: re-enable the dial", isOn: $engine.settings.autoDial)
            }
        }
    }

    private func shortcut(_ title: String, _ symbol: String, _ hint: String, key: KeyEquivalent, shift: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(tint)
                Text(title).font(.system(size: 12.5, weight: .medium))
                Spacer()
                KeyHint(text: hint)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(Theme.surface2.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .keyboardShortcut(key, modifiers: shift ? [.command, .shift] : .command)
    }

    private func auto(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title).font(.system(size: 11.5)).foregroundStyle(Theme.dim)
            Spacer()
            Toggle("", isOn: isOn.animation(.snappy)).labelsHidden().toggleStyle(.switch).controlSize(.mini)
        }
    }
}

// MARK: - Everything currently set on the buds

private func actionName(_ a: UInt8) -> String {
    switch a {
    case 1: return "No action"
    case 2: return "Play / pause"
    case 3: return "Answer calls"
    case 8: return "Previous track"
    case 9: return "Next track"
    case 11: return "Voice assistant"
    case 17: return "Low-lag mode"
    case 22: return "Noise control"
    case 23: return "Volume control"
    case 25: return "Answer / mute mic"
    case 26: return "Hang up / decline"
    default: return "Action \(a)"
    }
}

private func typeName(_ t: UInt8) -> String {
    switch t {
    case 1: return "Single press"
    case 2: return "Double press"
    case 3: return "Triple press"
    case 7: return "Press & hold"
    case 10: return "Rotate"
    default: return "Gesture \(t)"
    }
}

private func dialOptions(_ e: GestureEntry) -> [UInt8] {
    switch (e.common, e.type) {
    case (1, 1), (1, 2), (1, 3): return [2, 9, 8, 11, 17, 1]
    case (1, 7): return [11, 17, 1]
    case (1, 10): return [23, 1]
    case (9, 2): return [3, 25, 1]
    case (9, 3): return [26, 1]
    default: return [e.action]
    }
}

struct OnBudsPanel: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint

    var body: some View {
        Panel(title: "SET ON YOUR BUDS", trailing: AnyView(refreshButton)) {
            if engine.gestures.isEmpty {
                Text(engine.connected ? "Reading from your buds…" : "Connect your buds to read their controls.")
                    .font(.system(size: 12.5)).foregroundStyle(Theme.dim).padding(.vertical, 8)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 22) { budsGroups }
                    VStack(alignment: .leading, spacing: 18) { budsGroups }
                }
            }
        }
        .animation(.smooth, value: engine.gestures)
    }

    @ViewBuilder private var budsGroups: some View {
        group("CASE DIAL", engine.dialEntries.sorted { ($0.common, $0.type) < ($1.common, $1.type) }, editable: true)
        VStack(alignment: .leading, spacing: 18) {
            group("LEFT BUD", engine.earEntries(2), editable: false)
            group("RIGHT BUD", engine.earEntries(3), editable: false)
        }
    }

    private var refreshButton: some View {
        Button { engine.refresh() } label: { Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .semibold)) }
            .buttonStyle(.plain).foregroundStyle(Theme.dim)
    }

    private func group(_ title: String, _ entries: [GestureEntry], editable: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            DotText(text: title, dot: 1.8, gap: 1.0, color: tint)
            ForEach(entries) { e in
                HStack(spacing: 8) {
                    Text(typeName(e.type) + (e.common == 9 ? " (calls)" : ""))
                        .font(.system(size: 12)).foregroundStyle(Theme.dim)
                    Spacer(minLength: 8)
                    if editable && dialOptions(e).count > 1 {
                        Menu {
                            ForEach(dialOptions(e), id: \.self) { a in
                                Button(actionName(a)) { engine.setGesture(e, action: a) }
                            }
                        } label: {
                            Text(actionName(e.action)).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.text)
                        }
                        .menuStyle(.borderlessButton).fixedSize()
                    } else {
                        Text(actionName(e.action)).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.text)
                    }
                }
                .frame(minWidth: 230)
            }
        }
    }
}

struct RecentPanel: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint
    private let df: DateFormatter = { let f = DateFormatter(); f.timeStyle = .medium; return f }()

    var body: some View {
        Panel(title: "RECENT") {
            VStack(alignment: .leading, spacing: 8) {
                if engine.events.isEmpty { Text("Nothing yet").font(.system(size: 12)).foregroundStyle(Theme.dim) }
                ForEach(engine.events.prefix(6)) { e in
                    HStack(spacing: 8) {
                        Image(systemName: e.press != nil ? "hand.tap.fill" : (e.up ? "arrow.clockwise" : "arrow.counterclockwise")).font(.system(size: 10, weight: .bold)).foregroundStyle(tint)
                        Image(systemName: e.symbol).font(.system(size: 11)).frame(width: 16)
                        Text(e.title).font(.system(size: 12)).lineLimit(1)
                        Spacer()
                        Text(df.string(from: e.date)).font(Theme.mono(10)).foregroundStyle(Theme.dim)
                    }
                    .transition(.asymmetric(insertion: .dropBlur(-14), removal: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: engine.events)
        }
    }
}


// MARK: - Dial presses

struct PressesPanel: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint

    var body: some View {
        VStack(spacing: 14) {
            Panel(title: "WHEN YOU PRESS THE DIAL") {
                VStack(spacing: 10) {
                    ForEach(DialEngine.pressTypes, id: \.key) { p in row(p) }
                    HStack(spacing: 10) {
                        Image(systemName: "hand.tap").frame(width: 18).foregroundStyle(Theme.dim)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Press & hold").font(.system(size: 12.5, weight: .medium))
                            Text("Handled by the buds (voice assistant, low-lag, none). Change it under Controls.")
                                .font(.system(size: 11)).foregroundStyle(Theme.dim)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(Theme.surface2.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            Panel(title: "HOW IT WORKS") {
                VStack(alignment: .leading, spacing: 8) {
                    note("Each press is sent by the buds as a media key: single = play/pause, double = next, triple = previous. CMF Dial catches it and runs your action instead.")
                    note("Picking an action here also sets that press on the buds to the matching media key, so you don't need the phone app.")
                    note("The buds' own double/triple taps use the same keys, so they trigger these actions too.")
                    HStack {
                        Text("Ignore keyboard media keys").font(.system(size: 12)).foregroundStyle(Theme.text)
                        Spacer()
                        Toggle("", isOn: $engine.settings.pressBluetoothOnly.animation(.snappy)).labelsHidden().toggleStyle(.switch).controlSize(.small)
                    }
                    if !engine.accessibilityOK {
                        Text("Needs Accessibility access (see the banner above).").font(.system(size: 11)).foregroundStyle(Theme.alert)
                    } else if !engine.tapRunning {
                        Text("Press detection isn't running yet. Quit and reopen CMF Dial once.").font(.system(size: 11)).foregroundStyle(Theme.alert)
                    }
                }
            }
        }
    }

    private func note(_ t: String) -> some View {
        Text(t).font(.system(size: 11.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ p: (key: String, title: String, buttonType: UInt8, budsAction: UInt8, mediaKey: Int)) -> some View {
        let current = engine.settings.press[p.key] ?? "leave"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: current == "leave" ? "hand.tap" : (Catalog.byID[current]?.symbol ?? "hand.tap"))
                    .frame(width: 18).foregroundStyle(current == "leave" ? Theme.dim : tint)
                    .contentTransition(.symbolEffect(.replace))
                Text(p.title).font(.system(size: 12.5, weight: .medium))
                Spacer()
                Picker("", selection: Binding(get: { current }, set: { engine.setPress(p.key, to: $0) })) {
                    Text("Leave as is").tag("leave")
                    ForEach(Catalog.categories, id: \.self) { cat in
                        Section(cat) {
                            ForEach(Catalog.actions.filter { $0.category == cat && !$0.isVolume && $0.id != "none" }) { a in
                                Label(a.title, systemImage: a.symbol).tag(a.id)
                            }
                        }
                    }
                }
                .labelsHidden().frame(width: 200)
            }
            if current == "shell" {
                TextField("e.g. open -a Safari", text: Binding(
                    get: { engine.settings.pressShell[p.key] ?? "" },
                    set: { engine.settings.pressShell[p.key] = $0 }))
                    .textFieldStyle(.roundedBorder)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(Theme.surface2.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .animation(.smooth, value: current)
    }
}
