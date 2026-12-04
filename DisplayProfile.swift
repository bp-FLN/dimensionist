import AppKit
import IOKit.graphics

struct DisplayProfile: Equatable {
    let vendorID: UInt32
    let productID: UInt32
    let nativeWidth: Int
    let nativeHeight: Int

    private var directory: String {
        "/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-" + String(vendorID, radix: 16)
    }
    private var file: String { "DisplayProductID-" + String(productID, radix: 16) }
    var url: URL { URL(fileURLWithPath: directory).appendingPathComponent(file) }

    init?(vendorID: UInt32, productID: UInt32, nativeWidth: Int, nativeHeight: Int) {
        guard (1...0x7fff).contains(vendorID), (1...0xffff).contains(productID),
              productID != kDisplayProductIDGeneric,
              (1...65535).contains(nativeWidth), (1...65535).contains(nativeHeight) else { return nil }
        self.vendorID = vendorID
        self.productID = productID
        self.nativeWidth = nativeWidth
        self.nativeHeight = nativeHeight
    }

    static func forDisplay(_ display: CGDirectDisplayID, modes: [CGDisplayMode]) -> DisplayProfile? {
        guard CGDisplayIsBuiltin(display) == 0 else { return nil }
        let native = modes.filter { $0.ioFlags & UInt32(kDisplayModeNativeFlag) != 0 }
        guard let panel = native.first, native.allSatisfy({
            $0.pixelWidth == panel.pixelWidth && $0.pixelHeight == panel.pixelHeight
        }) else { return nil }
        return DisplayProfile(vendorID: CGDisplayVendorNumber(display), productID: CGDisplayModelNumber(display),
                              nativeWidth: panel.pixelWidth, nativeHeight: panel.pixelHeight)
    }

    func propertyList() throws -> Data {
        var records: [Data] = []
        var seen = Set<Data>()
        func add(_ words: [UInt32]) {
            let record = words.map(\.bigEndian).withUnsafeBytes { Data($0) }
            if seen.insert(record).inserted { records.append(record) }
        }
        // Scale logical width from the panel's native width down to one third.
        // Round height to the nearest pixel for non-integral aspect ratios.
        for logicalWidth in stride(from: nativeWidth, through: (nativeWidth + 2) / 3, by: -32) {
            let width = UInt32(logicalWidth)
            let height = UInt32(max(1, (logicalWidth * nativeHeight + nativeWidth / 2) / nativeWidth))
            add([width, height])
            add([2 * width, 2 * height])
            add([2 * width, 2 * height, 0x9, 0x00200000])
        }
        return try PropertyListSerialization.data(fromPropertyList: [
            "DisplayVendorID": vendorID, "DisplayProductID": productID, "scale-resolutions": records
        ], format: .xml, options: 0)
    }

    // The payload is generated locally. A hard link publishes a complete file and fails
    // atomically if another tool has already created an override for this model.
    private func installCommand() throws -> String {
        let payload = try propertyList().base64EncodedString()
        return """
        set -eu
        directory='\(directory)'
        /bin/mkdir -p "$directory"
        temporary=$(/usr/bin/mktemp "$directory/.dimensionist.XXXXXXXX")
        trap '/bin/rm -f "$temporary"' EXIT
        /usr/bin/printf '%s' '\(payload)' | /usr/bin/base64 -D > "$temporary"
        /usr/bin/plutil -lint "$temporary" >/dev/null
        /bin/chmod 644 "$temporary"
        /bin/link "$temporary" "$directory/\(file)"
        """
    }

    func install() throws {
        let shell = try installCommand().replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        guard let script = NSAppleScript(source: "do shell script \"\(shell)\" with administrator privileges") else {
            throw CocoaError(.executableLoad)
        }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        if let error {
            let code = (error[NSAppleScript.errorNumber] as? NSNumber)?.intValue ?? 1
            if code == -128 { throw CancellationError() }
            let reason = error[NSAppleScript.errorMessage] as? String ?? "Could not install the scaling profile."
            throw NSError(domain: "Dimensionist.Profile", code: code,
                          userInfo: [NSLocalizedDescriptionKey: reason])
        }
    }
}
