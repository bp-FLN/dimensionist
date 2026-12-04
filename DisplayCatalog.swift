import AppKit

struct Resolution: Hashable {
    let width: Int
    let height: Int
    let pixelWidth: Int
    let pixelHeight: Int

    init(_ mode: CGDisplayMode) {
        width = mode.width
        height = mode.height
        pixelWidth = mode.pixelWidth
        pixelHeight = mode.pixelHeight
    }

    var title: String { "\(width) × \(height)" }
    var isHiDPI: Bool { pixelWidth > width && pixelHeight > height }

    func matches(_ search: String) -> Bool {
        let query = search.lowercased().replacingOccurrences(of: "×", with: "x")
            .filter { !$0.isWhitespace }
        return query.isEmpty || "\(width)x\(height)".contains(query)
    }
}

struct ModeChoice: Identifiable {
    let mode: CGDisplayMode
    let id: Resolution

    var rate: String? {
        guard mode.refreshRate > 0 else { return nil }
        return mode.refreshRate.formatted(.number.precision(.fractionLength(0...2))) + " Hz"
    }
}

struct Display: Identifiable {
    let id: CGDirectDisplayID
    let name: String
    let isBuiltIn: Bool
    let profile: DisplayProfile?
    let current: CGDisplayMode
    let choices: [ModeChoice]

    static func connected() -> [Display] {
        NSScreen.screens.compactMap { screen in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            guard let id = (screen.deviceDescription[key] as? NSNumber)?.uint32Value,
                  let current = CGDisplayCopyDisplayMode(id) else { return nil }
            let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
            let modes = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode] ?? []
            let usable = modes.filter { $0.isUsableForDesktopGUI() } + [current]
            // One row per desktop and backing size. Preserve the active refresh rate when possible.
            func preference(_ mode: CGDisplayMode) -> (Int, Double, Double, Int32) {
                (mode.ioDisplayModeID == current.ioDisplayModeID ? 0 : 1,
                 abs(mode.refreshRate - current.refreshRate), -mode.refreshRate, mode.ioDisplayModeID)
            }
            let choices = Dictionary(grouping: usable, by: Resolution.init).compactMap { size, variants in
                variants.min { preference($0) < preference($1) }.map { ModeChoice(mode: $0, id: size) }
            }.sorted {
                ($0.id.width, $0.id.height, $0.id.pixelWidth, $0.id.pixelHeight) >
                ($1.id.width, $1.id.height, $1.id.pixelWidth, $1.id.pixelHeight)
            }
            return Display(id: id, name: screen.localizedName, isBuiltIn: CGDisplayIsBuiltin(id) != 0,
                           profile: DisplayProfile.forDisplay(id, modes: modes),
                           current: current, choices: choices)
        }
    }
}

func configure(_ display: CGDirectDisplayID, mode: CGDisplayMode, scope: CGConfigureOption) -> CGError {
    var transaction: CGDisplayConfigRef?
    let start = CGBeginDisplayConfiguration(&transaction)
    guard start == .success, let transaction else { return start == .success ? .failure : start }
    let result = CGConfigureDisplayWithDisplayMode(transaction, display, mode, nil)
    guard result == .success else {
        CGCancelDisplayConfiguration(transaction)
        return result
    }
    return CGCompleteDisplayConfiguration(transaction, scope)
}
