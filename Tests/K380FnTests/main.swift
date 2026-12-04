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
            "system en",
            Language.resolve(preferredLanguages: ["en-US"], override: .system) == .en
        )
        check(
            "system pt-BR falls back to English",
            Language.resolve(preferredLanguages: ["pt-BR"], override: .system) == .en
        )
        check(
            "system pt-BR then zh-Hans uses Simplified Chinese",
            Language.resolve(preferredLanguages: ["pt-BR", "zh-Hans"], override: .system) == .zhHans
        )
        check(
            "system fr falls back en",
            Language.resolve(preferredLanguages: ["fr-FR"], override: .system) == .en
        )
        for tag in ["zh-Hans", "zh-Hans-CN", "zh_Hans_SG", "zh-CN", "zh-SG", "zh"] {
            check(
                "system \(tag) uses zh-Hans",
                Language.resolve(preferredLanguages: [tag, "en-US"], override: .system) == .zhHans
            )
        }
        check(
            "system en then zh-Hans uses en",
            Language.resolve(preferredLanguages: ["en-US", "zh-Hans"], override: .system) == .en
        )
        for tag in ["zh-Hant", "zh-Hant-CN", "zh-TW", "zh-HK"] {
            check(
                "system \(tag) falls back to English",
                Language.resolve(preferredLanguages: [tag], override: .system) == .en
            )
        }
        check(
            "legacy pt-BR override is unsupported",
            LanguagePreference(rawValue: "pt-BR") == nil
        )
        check(
            "override zh-Hans",
            Language.resolve(preferredLanguages: ["en-US"], override: .zhHans) == .zhHans
        )
        check(
            "override English on a Simplified Chinese system",
            Language.resolve(preferredLanguages: ["zh-Hans-CN"], override: .en) == .en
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
        let resourcesURL = URL(fileURLWithPath: resources)
        let en = parseStrings(resourcesURL.appendingPathComponent("en.lproj/Localizable.strings"))
        for code in LanguageCode.allCases {
            let locale = code.lprojName
            let strings = parseStrings(resourcesURL.appendingPathComponent("\(locale).lproj/Localizable.strings"))
            check("parse \(locale)", !strings.isEmpty)

            let missing = Set(en.keys).subtracting(strings.keys).sorted()
            let extra = Set(strings.keys).subtracting(en.keys).sorted()
            check("\(locale) has all en keys", missing.isEmpty, missing.joined(separator: ","))
            check("\(locale) has only en keys", extra.isEmpty, extra.joined(separator: ","))
            for kind in kinds {
                let keys = [StatusPresentation.primaryKey(kind), StatusPresentation.barTextKey(kind)]
                    + [StatusPresentation.detailKey(kind)].compactMap { $0 }
                for key in keys {
                    check("\(locale) \(key)", strings[key]?.isEmpty == false)
                }
            }
        }

        let zhPermissions = parseStrings(resourcesURL.appendingPathComponent("zh-Hans.lproj/InfoPlist.strings"))
        check("zh-Hans input monitoring description", zhPermissions["NSInputMonitoringUsageDescription"]?.isEmpty == false)
        check("zh-Hans notification description", zhPermissions["NSUserNotificationsUsageDescription"]?.isEmpty == false)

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
