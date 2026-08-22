import Foundation

enum HIDReport {
    static let vendorID = 0x046D
    static let productID = 0xB342
    /// B342 = K380, B362 = K380 for Mac. Name “K380” is also accepted.
    static let productIDs: Set<Int> = [0xB342, 0xB362]
    static let reportID: CFIndex = 0x10

    /// Function keys primary (media needs Fn).
    static let fKeysPrimary: [UInt8] = [0x10, 0xFF, 0x0B, 0x1E, 0x00, 0x00, 0x00]
    /// Media / smart keys primary (factory-like).
    static let mediaPrimary: [UInt8] = [0x10, 0xFF, 0x0B, 0x1E, 0x01, 0x00, 0x00]

    static func payload(fKeysPrimary wanted: Bool) -> [UInt8] {
        wanted ? fKeysPrimary : mediaPrimary
    }
}
