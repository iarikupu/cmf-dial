import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum AppIcons {
    static func icon(_ bundleID: String, size: CGFloat) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let img = NSWorkspace.shared.icon(forFile: url.path)
        img.size = NSSize(width: size, height: size)
        return img
    }
}

// MARK: - Per-app dial

/// The job's symbol on a tile of the job's colour.
struct JobTile: View {
    let presetID: String
    var size: CGFloat = 22
    var body: some View {
        let p = Catalog.presetByID[presetID]
        Image(systemName: p?.symbol ?? "questionmark")
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(Theme.ink(presetID))
            .frame(width: size, height: size)
            .background(Theme.dial(presetID), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .contentTransition(.symbolEffect(.replace))
    }
}

struct AppsPanel: View {
    @EnvironmentObject var engine: DialEngine

    private var presets: [Preset] { Catalog.presets.filter { $0.id != "custom" } }

    var body: some View {
        VStack(spacing: 14) {
            Panel(title: "PER-APP DIAL", trailing: AnyView(addMenu)) {
                VStack(spacing: 8) {
                    if engine.settings.appProfiles.isEmpty {
                        Text("No apps yet. Add one and the dial does its own job whenever that app is in front.")
                            .font(.system(size: 12.5)).foregroundStyle(Theme.dim).padding(.vertical, 6)
                    }
                    ForEach(engine.settings.appProfiles) { p in row(p) }
                    HStack(spacing: 10) {
                        Image(systemName: "square.dashed").frame(width: 22).foregroundStyle(Theme.dim)
                        Text("Every other app").font(.system(size: 12.5, weight: .medium))
                        Spacer()
                        JobTile(presetID: engine.settings.presetID, size: 20)
                        Text(Catalog.presetByID[engine.settings.presetID]?.title ?? "").font(.system(size: 12)).foregroundStyle(Theme.text)
                        Text("(sidebar)").font(.system(size: 11)).foregroundStyle(Theme.dim)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(Theme.surface2.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            Panel(title: "HOW IT WORKS") {
                VStack(alignment: .leading, spacing: 8) {
                    note("While one of these apps is in front, turning the dial does that app's job. Everywhere else it follows your choice in the sidebar.")
                    note("An app here that isn't set to Switch Apps can't be left with the dial. Use ⌘Tab or click another app.")
                    note("A fast spin makes scroll, zoom, arrow, seek, brush and brightness steps bigger. Turn that off under Settings.")
                }
            }
        }
    }

    private func note(_ t: String) -> some View {
        Text(t).font(.system(size: 11.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ p: AppProfile) -> some View {
        let inFront = engine.frontBundleID == p.bundleID
        let c = Theme.dial(p.presetID)
        return HStack(spacing: 10) {
            Group {
                if let icon = AppIcons.icon(p.bundleID, size: 22) { Image(nsImage: icon) } else { Image(systemName: "app").foregroundStyle(Theme.dim) }
            }
            .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(p.name).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                if inFront { Text("IN FRONT NOW").font(Theme.mono(9)).foregroundStyle(c).transition(.opacity) }
            }
            Spacer()
            JobTile(presetID: p.presetID)
            Picker("", selection: Binding(get: { p.presetID }, set: { v in withAnimation(.smooth) { engine.setProfile(p.bundleID, preset: v) } })) {
                ForEach(presets) { pr in Label(pr.title, systemImage: pr.symbol).tag(pr.id) }
            }
            .labelsHidden().frame(width: 190)
            Button { engine.removeProfile(p.bundleID) } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.dim)
                    .frame(width: 22, height: 22).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Remove \(p.name)")
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(inFront ? c.opacity(0.12) : Theme.surface2.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(inFront ? c.opacity(0.6) : .clear))
        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
    }

    /// Apps that are open right now and don't have a profile yet.
    private var runningApps: [(id: String, name: String)] {
        let taken = Set(engine.settings.appProfiles.map(\.bundleID))
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.processIdentifier != getpid() }
            .compactMap { app -> (id: String, name: String)? in
                guard let id = app.bundleIdentifier, !taken.contains(id), seen.insert(id).inserted else { return nil }
                return (id, app.localizedName ?? id)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var addMenu: some View {
        Menu {
            Section("Open apps") {
                ForEach(runningApps, id: \.id) { app in
                    Button { engine.addProfile(bundleID: app.id, name: app.name) } label: {
                        if let icon = AppIcons.icon(app.id, size: 16) { Label { Text(app.name) } icon: { Image(nsImage: icon) } } else { Text(app.name) }
                    }
                }
            }
            Divider()
            Button("Choose an app…") { chooseApp() }
        } label: {
            Label("Add app", systemImage: "plus").font(.system(size: 11.5, weight: .medium))
        }
        .menuStyle(.borderlessButton).fixedSize()
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        var name = FileManager.default.displayName(atPath: url.path)
        if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
        engine.addProfile(bundleID: id, name: name)
    }
}

// MARK: - General settings

struct GeneralPanel: View {
    @EnvironmentObject var engine: DialEngine
    @Environment(\.dialTint) private var tint

    var body: some View {
        Panel(title: "GENERAL") {
            VStack(spacing: 8) {
                toggleRow("Launch at login", "power",
                          isOn: Binding(get: { engine.launchAtLogin }, set: { engine.setLaunchAtLogin($0) }),
                          note: engine.loginItem == .requiresApproval ? "Approve CMF Dial in System Settings → General → Login Items." : nil)
                toggleRow("Spin faster for bigger steps", "speedometer", isOn: $engine.settings.accelerate,
                          note: "Scroll, zoom, arrows, seek, brush and brightness move up to 3× per click while the dial spins quickly.")
                toggleRow("Warn when battery is low", "battery.25", isOn: $engine.settings.lowBatteryWarning,
                          note: "A notification when an earbud or the case reaches 15%.")
                HStack(spacing: 10) {
                    Image(systemName: "menubar.rectangle").frame(width: 18).foregroundStyle(tint)
                    Text("Menu bar shows").font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Picker("", selection: $engine.settings.menuBarBattery.animation(.snappy)) {
                        Text("Icon only").tag("off"); Text("Earbuds %").tag("buds"); Text("Case %").tag("case")
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 250)
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(Theme.surface2.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .onAppear { engine.refreshLoginItem() }
    }

    private func toggleRow(_ title: String, _ symbol: String, isOn: Binding<Bool>, note: String?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).frame(width: 18).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12.5, weight: .medium))
                if let note { Text(note).font(.system(size: 11)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer()
            Toggle("", isOn: isOn.animation(.snappy)).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(Theme.surface2.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
