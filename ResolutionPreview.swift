import AppKit

@MainActor
func showMessage(_ title: String, _ detail: String) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = detail
    alert.addButton(withTitle: "OK")
    NSApp.activate(ignoringOtherApps: true)
    alert.runModal()
}

@MainActor
func preview(_ choice: ModeChoice, on display: Display) {
    guard let live = Display.connected().first(where: { $0.id == display.id }),
          let selected = live.choices.first(where: { $0.id == choice.id }) else {
        showMessage("Mode unavailable", "The display or its available resolutions changed.")
        return
    }
    let original = live.current
    let target = selected.mode
    guard original.ioDisplayModeID != target.ioDisplayModeID else { return }
    let result = configure(live.id, mode: target, scope: .forAppOnly)
    guard result == .success else {
        showMessage("Couldn’t switch resolution", "macOS returned display error \(result.rawValue).")
        return
    }

    let alert = NSAlert()
    alert.messageText = "Keep \(choice.id.title)?"
    alert.informativeText = "\(live.name) will return to \(Resolution(original).title) after 15 seconds."
    alert.addButton(withTitle: "Keep")
    alert.addButton(withTitle: "Revert").keyEquivalent = "\u{1b}"
    let timer = Timer(timeInterval: 15, repeats: false) { _ in NSApp.abortModal() }
    RunLoop.main.add(timer, forMode: .modalPanel)
    NSApp.activate(ignoringOtherApps: true)
    let keep = alert.runModal() == .alertFirstButtonReturn
    timer.invalidate()

    // Hot-unplug or a change in System Settings may have superseded the preview.
    guard CGDisplayCopyDisplayMode(live.id)?.ioDisplayModeID == target.ioDisplayModeID else { return }
    if keep {
        let result = configure(live.id, mode: target, scope: .permanently)
        if result == .success { return }
        let restore = configure(live.id, mode: original, scope: .forAppOnly)
        let detail = restore == .success ? "Previous resolution restored." : "Quit Dimensionist to end the temporary change."
        showMessage("Couldn’t save resolution", "macOS returned display error \(result.rawValue). \(detail)")
    } else {
        let result = configure(live.id, mode: original, scope: .forAppOnly)
        if result != .success {
            showMessage("Couldn’t restore resolution", "Quit Dimensionist to end the temporary change.")
        }
    }
}
