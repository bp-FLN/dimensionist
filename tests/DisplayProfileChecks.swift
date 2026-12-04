import Foundation

// Run with: swiftc DisplayProfile.swift tests/DisplayProfileChecks.swift -o /tmp/profile-checks && /tmp/profile-checks
@main
struct DisplayProfileChecks {
    static func main() throws {
        for (width, height) in [(2560, 1600), (3440, 1440), (1080, 1920), (2256, 1504)] {
            let profile = DisplayProfile(vendorID: 0x1234, productID: 0xabcd, nativeWidth: width, nativeHeight: height)!
            let plist = try PropertyListSerialization.propertyList(from: profile.propertyList(), format: nil) as! [String: Any]
            precondition(plist["DisplayVendorID"] as? Int == 0x1234 && plist["DisplayProductID"] as? Int == 0xabcd)
            precondition(profile.url.lastPathComponent == "DisplayProductID-abcd")
            let records = plist["scale-resolutions"] as! [Data]
            precondition(Set(records).count == records.count)
            let scaled = records.filter { $0.count == 16 }
            precondition(scaled.count == (width - (width + 2) / 3) / 32 + 1)
            var widths = Set<Int>()
            for record in scaled {
                let words = stride(from: 0, to: 16, by: 4).map { offset in
                    record[offset..<(offset + 4)].reduce(0) { ($0 << 8) | Int($1) }
                }
                let logicalWidth = words[0] / 2
                precondition(widths.insert(logicalWidth).inserted)
                precondition(logicalWidth * 2 == words[0] && (width - logicalWidth).isMultiple(of: 32))
                precondition(logicalWidth >= (width + 2) / 3 && logicalWidth <= width)
                let idealHeight = Double(logicalWidth) * Double(height) / Double(width)
                precondition(words[1] == Int(idealHeight.rounded()) * 2)
                precondition(words[2] == 9 && words[3] == 0x00200000)
                precondition(records.contains(Data(record.prefix(8))))
            }
            precondition(widths.contains(width))
        }
        precondition(DisplayProfile(vendorID: 0, productID: 1, nativeWidth: 1920, nativeHeight: 1080) == nil)
        precondition(DisplayProfile(vendorID: 1, productID: 0, nativeWidth: 1920, nativeHeight: 1080) == nil)
        precondition(DisplayProfile(vendorID: 1, productID: 2, nativeWidth: 0, nativeHeight: 1080) == nil)
        print("Generic display profile checks passed.")
    }
}
