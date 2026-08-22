import Foundation

@main
enum Tests {
    static func main() {
        var failed = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            if ok {
                print("ok  \(name)")
            } else {
                failed += 1
                print("FAIL \(name) \(detail)")
            }
        }

        check("VID", HIDReport.vendorID == 0x046D)
        check("PID", HIDReport.productID == 0xB342)
        check("PID K380 for Mac", HIDReport.productIDs.contains(0xB362))
        check("fkeys payload", HIDReport.fKeysPrimary == [0x10, 0xFF, 0x0B, 0x1E, 0x00, 0x00, 0x00])
        check("media payload", HIDReport.mediaPrimary == [0x10, 0xFF, 0x0B, 0x1E, 0x01, 0x00, 0x00])
        check("payload helper fkeys", HIDReport.payload(fKeysPrimary: true) == HIDReport.fKeysPrimary)
        check("payload helper media", HIDReport.payload(fKeysPrimary: false) == HIDReport.mediaPrimary)

        check(
            "system pt-BR",
            Language.resolve(preferredLanguages: ["pt-BR"], override: .system) == .ptBR
        )
        check(
            "system pt",
            Language.resolve(preferredLanguages: ["pt"], override: .system) == .ptBR
        )
        check(
            "system pt-PT still Portuguese",
            Language.resolve(preferredLanguages: ["pt-PT"], override: .system) == .ptBR
        )
        check(
            "system en",
            Language.resolve(preferredLanguages: ["en-US"], override: .system) == .en
        )
        check(
            "system en then pt uses en",
            Language.resolve(preferredLanguages: ["en-US", "pt-BR"], override: .system) == .en
        )
        check(
            "system pt then en uses pt",
            Language.resolve(preferredLanguages: ["pt-BR", "en-US"], override: .system) == .ptBR
        )
        check(
            "system fr falls back en",
            Language.resolve(preferredLanguages: ["fr-FR"], override: .system) == .en
        )
        check(
            "override wins over system",
            Language.resolve(preferredLanguages: ["pt-BR"], override: .en) == .en
        )
        check(
            "override pt-BR",
            Language.resolve(preferredLanguages: ["en-US"], override: .ptBR) == .ptBR
        )

        check("notify same status", NotificationPolicy.shouldNotify(to: .writeFailed, from: .writeFailed) == false)
        check("notify applied to writeFailed", NotificationPolicy.shouldNotify(to: .writeFailed, from: .applied) == true)
        check("notify applied to permission", NotificationPolicy.shouldNotify(to: .permissionRequired, from: .applied) == true)
        check("notify waiting from applied", NotificationPolicy.shouldNotify(to: .waitingForDevice, from: .applied) == true)
        check("notify waiting from retrying", NotificationPolicy.shouldNotify(to: .waitingForDevice, from: .retrying) == true)
        check("notify waiting from nil", NotificationPolicy.shouldNotify(to: .waitingForDevice, from: nil) == false)
        check("notify applied silent", NotificationPolicy.shouldNotify(to: .applied, from: .writeFailed) == false)
        check("notify retrying silent", NotificationPolicy.shouldNotify(to: .retrying, from: .writeFailed) == false)

        let kinds: [StatusPresentation.Kind] = [
            .appliedOn, .appliedOff, .waiting, .permission, .writeFailed, .retrying
        ]
        check(
            "kind on",
            StatusPresentation.kind(status: .applied, fKeysPrimary: true) == .appliedOn
        )
        check(
            "kind off",
            StatusPresentation.kind(status: .applied, fKeysPrimary: false) == .appliedOff
        )

        let resources = CommandLine.arguments.dropFirst().first ?? "Resources"
        let enURL = URL(fileURLWithPath: resources).appendingPathComponent("en.lproj/Localizable.strings")
        let ptURL = URL(fileURLWithPath: resources).appendingPathComponent("pt-BR.lproj/Localizable.strings")
        let en = parseStrings(enURL)
        let pt = parseStrings(ptURL)
        check("parse en", !en.isEmpty, "count=\(en.count)")
        check("parse pt-BR", !pt.isEmpty, "count=\(pt.count)")

        let missingInPt = en.keys.filter { pt[$0] == nil }.sorted()
        let extraInPt = pt.keys.filter { en[$0] == nil }.sorted()
        check("pt-BR has all en keys", missingInPt.isEmpty, missingInPt.joined(separator: ","))
        check("en has all pt-BR keys", extraInPt.isEmpty, extraInPt.joined(separator: ","))

        for kind in kinds {
            let key = StatusPresentation.primaryKey(kind)
            check("en \(key)", en[key] != nil)
            check("pt \(key)", pt[key] != nil)
            let text = StatusPresentation.barTextKey(kind)
            check("en \(text)", en[text] != nil)
        }

        if failed > 0 {
            print("\(failed) failed")
            exit(1)
        }
        print("all tests passed")
    }

    static func parseStrings(_ url: URL) -> [String: String] {
        guard let data = try? Data(contentsOf: url) else { return [:] }
        let content = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .utf16)
            ?? ""
        var result: [String: String] = [:]
        let pattern = #"\"((?:\\.|[^\"\\])*)\"\s*=\s*\"((?:\\.|[^\"\\])*)\"\s*;"#
        let regex = try! NSRegularExpression(pattern: pattern)
        let ns = content as NSString
        for match in regex.matches(in: content, range: NSRange(location: 0, length: ns.length)) {
            let key = unescape(ns.substring(with: match.range(at: 1)))
            let value = unescape(ns.substring(with: match.range(at: 2)))
            result[key] = value
        }
        return result
    }

    static func unescape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\\"", with: "\"")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }
}
