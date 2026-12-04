import SwiftUI

@main
struct Dimensionist: App {
    var body: some Scene {
        MenuBarExtra("Dimensionist", systemImage: "display") {
            ResolutionMenu()
        }
        .menuBarExtraStyle(.window)
    }
}

// Use the property wrapper directly. The standalone SDK 27 omits the SwiftUI State macro plugin.
private typealias ViewState<Value> = SwiftUI.State<Value>

struct ResolutionMenu: View {
    @ViewState private var displays: [Display] = []
    @ViewState private var selection: CGDirectDisplayID = 0
    @ViewState private var search = ""
    @ViewState private var hiDPIOnly = true
    @ViewState private var hovered: Resolution?

    private var display: Display? { displays.first { $0.id == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let display {
                displayHeader(display)
                TextField("Find resolution", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                Picker("Mode filter", selection: $hiDPIOnly) {
                    Text("HiDPI").tag(true)
                    Text("All modes").tag(false)
                }
                .pickerStyle(.segmented).labelsHidden().padding(.horizontal, 12).padding(.bottom, 9)
                Divider()
                modeList(display)
            } else {
                Text("No active display found").foregroundStyle(.secondary).padding()
            }
            Divider()
            HStack {
                if let display, let profile = display.profile {
                    Menu("Scaling profile") {
                        if FileManager.default.fileExists(atPath: profile.url.path) {
                            Button("Show installed profile in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([profile.url])
                            }
                        } else {
                            Button("Install extra HiDPI sizes…") { install(profile, for: display) }
                        }
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.link)
            }
            .font(.caption).padding(.horizontal, 14).padding(.vertical, 8)
        }
        .frame(width: 304)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in refresh() }
    }

    private func displayHeader(_ display: Display) -> some View {
        HStack(spacing: 10) {
            Image(systemName: display.isBuiltIn ? "laptopcomputer" : "display")
                .font(.system(size: 23)).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Menu {
                    ForEach(displays) { item in
                        Button {
                            select(item)
                        } label: {
                            if item.id == selection { Label(item.name, systemImage: "checkmark") }
                            else { Text(item.name) }
                        }
                    }
                } label: { Text(display.name).font(.headline) }
                .menuStyle(.borderlessButton).fixedSize()
                .accessibilityLabel("Display, \(display.name)")
                let current = ModeChoice(mode: display.current, id: Resolution(display.current))
                Text(([current.id.title, current.id.isHiDPI ? "HiDPI" : nil, current.rate] as [String?])
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding([.horizontal, .top], 14)
    }

    @ViewBuilder
    private func modeList(_ display: Display) -> some View {
        let choices = display.choices.filter { (!hiDPIOnly || $0.id.isHiDPI) && $0.id.matches(search) }
        if choices.isEmpty {
            Text("No matching resolutions").foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 292)
        } else {
            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(choices) { choice in
                        let active = choice.mode.ioDisplayModeID == display.current.ioDisplayModeID
                        Button {
                            preview(choice, on: display)
                            refresh()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "checkmark").fontWeight(.semibold)
                                    .foregroundStyle(Color.accentColor).opacity(active ? 1 : 0)
                                    .frame(width: 14)
                                Text(choice.id.title).monospacedDigit()
                                Spacer()
                                if !hiDPIOnly && choice.id.isHiDPI { Text("HiDPI").font(.caption).foregroundStyle(.secondary) }
                                if let rate = choice.rate { Text(rate).font(.caption).foregroundStyle(.secondary) }
                            }
                            .padding(.horizontal, 8).frame(height: 27)
                            .background(hovered == choice.id ? Color.primary.opacity(0.08) : .clear,
                                        in: RoundedRectangle(cornerRadius: 5))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(choice.id.title)\(choice.id.isHiDPI ? ", HiDPI" : "")\(active ? ", current" : "")")
                        .onHover { inside in
                            if inside { hovered = choice.id }
                            else if hovered == choice.id { hovered = nil }
                        }
                    }
                }
                .padding(5)
            }
            .frame(height: 292)
            .id("\(selection)-\(hiDPIOnly)-\(search)")
        }
    }

    private func select(_ display: Display) {
        selection = display.id
        search = ""
        hiDPIOnly = display.choices.contains { $0.id.isHiDPI }
    }

    private func refresh() {
        displays = Display.connected()
        if display == nil, let next = displays.first(where: { !$0.isBuiltIn }) ?? displays.first {
            select(next)
        }
    }

    private func install(_ profile: DisplayProfile, for display: Display) {
        let alert = NSAlert()
        alert.messageText = "Add HiDPI sizes for \(display.name)?"
        alert.informativeText = "This profile applies to all displays of this model. macOS will ask for an administrator password. Reconnect the monitor or restart your Mac to load the new sizes."
        alert.addButton(withTitle: "Install Profile")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        guard Display.connected().contains(where: { $0.id == display.id && $0.profile == profile }) else {
            showMessage("Display changed", "Select the connected display again.")
            refresh()
            return
        }
        do {
            try profile.install()
            refresh()
            showMessage("Scaling profile installed", "Reconnect your monitor. If the extra sizes are still missing, restart your Mac.")
        } catch is CancellationError {
            return
        } catch {
            showMessage("Couldn’t install scaling profile", error.localizedDescription)
        }
    }
}
