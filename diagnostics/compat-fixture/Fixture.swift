import Darwin
import Foundation
import SwiftUI
import UIKit

private let bindingGroups: [(String, [String])] = [
    ("Locale.Region", [
        "$s10Foundation6LocaleV6RegionV10identifierSSvg",
        "$s10Foundation6LocaleV6RegionV13stringLiteralAESS_tcfC",
        "$s10Foundation6LocaleV6RegionV2eeoiySbAE_AEtFZ",
        "$s10Foundation6LocaleV6RegionV9hashValueSivg",
        "$s10Foundation6LocaleV6RegionVMa",
        "$s10Foundation6LocaleV6RegionVSEAAMc",
        "$s10Foundation6LocaleV6RegionVSeAAMc",
        "$s10Foundation6LocaleV6RegionVSHAAMc",
        "$s10Foundation6LocaleV6RegionVSQAAMc",
    ]),
    ("URL parts", [
        "$s10Foundation3URLV4host14percentEncodedSSSgSb_tF",
        "$s10Foundation3URLV4path14percentEncodedSSSb_tF",
        "$s10Foundation3URLV4user14percentEncodedSSSgSb_tF",
        "$s10Foundation3URLV5query14percentEncodedSSSgSb_tF",
        "$s10Foundation3URLV8fragment14percentEncodedSSSgSb_tF",
        "$s10Foundation3URLV8password14percentEncodedSSSgSb_tF",
    ]),
    ("UIKit shims", [
        "$s5UIKit25UIBackgroundConfigurationV8listCellACyFZ",
        "$s5UIKit26UIListContentConfigurationV6headerACyFZ",
    ]),
    ("SwiftUI shims", [
        "$s7SwiftUI4FontV6system4size6weight6designAC12CoreGraphics7CGFloatV_AC6WeightVSgAC6DesignOSgtFZ",
    ]),
]

struct FixtureSummary {
    let passed: Bool
    let revision: String
    let version: String
    let build: String
    let lines: [String]
}

struct FixtureView: View {
    let summary: FixtureSummary
    @State private var count = 0

    var body: some View {
        VStack(spacing: 18) {
            Text("Encore Compat Fixture")
                .font(.title2)
                .bold()
            Text("Revision \(summary.revision) · v\(summary.version) (\(summary.build))")
                .font(.caption)
                .foregroundColor(.secondary)
            Text(summary.passed ? "PASS" : "FAIL")
                .font(.largeTitle)
                .bold()
                .foregroundColor(summary.passed ? .green : .red)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(summary.lines, id: \.self) { line in
                    Text(line)
                        .font(.system(size: 13, design: .monospaced))
                }
            }
            Divider()
            Text("SwiftUI state: \(count)")
                .font(.title3)
            Button("Increment") { count += 1 }
                .buttonStyle(.borderedProminent)
            Text("Tap Increment to verify the SwiftUI state update.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(24)
    }
}

@MainActor
enum FixtureChecks {
    static func region() -> (Bool, String) {
        let a = Locale.Region("us")
        let b = Locale.Region("US")
        let set: Set<Locale.Region> = [a, b]
        guard a == b, set.count == 1, a.hashValue == b.hashValue else {
            return (false, "equality/hash/Set mismatch")
        }
        guard b.identifier == "US" else { return (false, "identifier \(b.identifier)") }
        guard let data = try? JSONEncoder().encode(b),
              let decoded = try? JSONDecoder().decode(Locale.Region.self, from: data),
              decoded == a, String(data: data, encoding: .utf8) == "\"US\"" else {
            return (false, "Codable round trip mismatch")
        }
        return (true, "equality/hash/Set/Codable")
    }

    static func urlParts() -> (Bool, String) {
        let cases: [(String, [String?], [String?])] = [
            ("https://us%40er:p%3Ass@example.com:8080/a%20b?q=%C3%A9#f%20g",
             ["us%40er", "p%3Ass", "example.com", "/a%20b", "q=%C3%A9", "f%20g"],
             ["us@er", "p:ss", "example.com", "/a b", "q=\u{e9}", "f g"]),
            ("https://user@example.com",
             ["user", nil, "example.com", "", nil, nil],
             ["user", nil, "example.com", "", nil, nil]),
        ]
        for (text, written, decoded) in cases {
            guard let url = URL(string: text) else { return (false, "bad URL \(text)") }
            let gotWritten: [String?] = [
                url.user(percentEncoded: true), url.password(percentEncoded: true),
                url.host(percentEncoded: true), url.path(percentEncoded: true),
                url.query(percentEncoded: true), url.fragment(percentEncoded: true),
            ]
            let gotDecoded: [String?] = [
                url.user(percentEncoded: false), url.password(percentEncoded: false),
                url.host(percentEncoded: false), url.path(percentEncoded: false),
                url.query(percentEncoded: false), url.fragment(percentEncoded: false),
            ]
            guard gotWritten == written, gotDecoded == decoded else {
                return (false, "\(text): \(gotWritten) / \(gotDecoded)")
            }
        }
        return (true, "encoded and decoded parts")
    }

    static func uiKit() -> (Bool, String) {
        let background = UIBackgroundConfiguration.listCell()
        var colored = background
        colored.backgroundColor = .systemBlue
        let header = UIListContentConfiguration.header()
        var titled = header
        titled.text = "Header"
        let view = UIListContentView(configuration: titled)
        guard colored.backgroundColor != nil,
              (view.configuration as? UIListContentConfiguration)?.text == "Header" else {
            return (false, "list configuration mismatch")
        }

        var hits = 0
        let control = UIControl()
        control.addAction(UIAction { _ in hits += 1 }, for: .primaryActionTriggered)
        control.performPrimaryAction()
        control.isEnabled = false
        control.performPrimaryAction()
        guard hits == 1 else { return (false, "performPrimaryAction hits \(hits)") }

        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        scroll.contentSize = CGSize(width: 100, height: 500)
        scroll.contentOffset = CGPoint(x: 0, y: 125)
        scroll.stopScrollingAndZooming()
        guard !scroll.isDragging, !scroll.isDecelerating, scroll.contentOffset.y == 125 else {
            return (false, "scroll stop mismatch")
        }
        return (true, "list configs/control action/scroll stop")
    }
}

@MainActor
enum FixtureRunner {
    static func run() -> (FixtureSummary, String) {
        let defaults = UserDefaults.standard
        let launch = defaults.integer(forKey: "launchCount") + 1
        defaults.set(launch, forKey: "launchCount")
        var installationID = defaults.string(forKey: "installationID") ?? ""
        if installationID.isEmpty {
            installationID = UUID().uuidString
            defaults.set(installationID, forKey: "installationID")
        }
        let bundleInfo = Bundle.main.infoDictionary ?? [:]
        let revision = (bundleInfo["EncoreFixtureRevision"] as? String) ?? "base"
        let shortVersion = (bundleInfo["CFBundleShortVersionString"] as? String) ?? "0"
        let build = (bundleInfo["CFBundleVersion"] as? String) ?? "0"

        let frameworks = Bundle.main.privateFrameworksPath ?? (Bundle.main.bundlePath + "/Frameworks")
        let candidates = [frameworks + "/EncoreApps16.dylib", frameworks + "/encore-lite/EncoreApps16.dylib", frameworks + "/e/EncoreApps16.dylib"]
        let libraryPath = candidates.first { FileManager.default.fileExists(atPath: $0) } ?? candidates[0]
        var encoreLoaded = false
        var encoreError = ""
        var handle: UnsafeMutableRawPointer?
        if let opened = libraryPath.withCString({ dlopen($0, RTLD_NOW) }) {
            handle = opened
            encoreLoaded = true
        } else {
            encoreError = dlerror().map { String(cString: $0) } ?? "dlopen failed"
        }

        var bindingLines: [String] = []
        var bindingsOK = encoreLoaded
        var resolved = 0
        var expected = 0
        for (group, symbols) in bindingGroups {
            var found = 0
            for symbol in symbols {
                expected += 1
                var image = ""
                if let handle, let pointer = symbol.withCString({ dlsym(handle, $0) }) {
                    var info = Dl_info()
                    if dladdr(UnsafeRawPointer(pointer), &info) != 0, let path = info.dli_fname {
                        image = URL(fileURLWithPath: String(cString: path)).lastPathComponent
                    }
                }
                if image == "EncoreApps16.dylib" {
                    found += 1
                    resolved += 1
                } else {
                    bindingLines.append("  FAIL \(symbol) -> \(image.isEmpty ? "missing" : image)")
                }
            }
            if found == symbols.count {
                bindingLines.append("  OK  \(group): \(found)/\(symbols.count)")
            } else {
                bindingsOK = false
            }
        }
        if !encoreLoaded { bindingsOK = false }

        let region = FixtureChecks.region()
        let url = FixtureChecks.urlParts()
        let uikit = FixtureChecks.uiKit()
        let passed = bindingsOK && region.0 && url.0 && uikit.0

        var lines = [
            statusLine(ok: bindingsOK, name: "Bindings: \(resolved)/\(expected) -> EncoreApps16.dylib"),
            statusLine(ok: region.0, name: "Locale.Region \(region.1)"),
            statusLine(ok: url.0, name: "URL parts \(url.1)"),
            statusLine(ok: uikit.0, name: "UIKit \(uikit.1)"),
        ]
        if !encoreLoaded { lines.insert("  FAIL dlopen: \(encoreError)", at: 0) }
        let summary = FixtureSummary(passed: passed, revision: revision, version: shortVersion, build: build, lines: lines)

        let device = UIDevice.current
        var report = "Encore Compat Fixture\n\(passed ? "PASS" : "FAIL")\n\n"
        report += "iOS \(device.systemVersion) · \(device.model) · pid \(ProcessInfo.processInfo.processIdentifier) · launch \(launch)\n"
        report += "app: revision \(revision) · v\(shortVersion) (\(build)) · installation \(installationID)\n"
        report += "Encore: \(libraryPath)\n\n"
        report += "Bindings:\n"
        report += bindingLines.joined(separator: "\n") + "\n\n"
        report += "Checks:\n"
        for line in lines { report += "  \(line)\n" }
        report += "\nUI: SwiftUI state starts at 0; tap Increment and confirm Count changes.\n"
        report += "Share this report to send the results.\n"
        return (summary, report)
    }
}

private func statusLine(ok: Bool, name: String) -> String {
    "\(ok ? "OK  " : "FAIL") \(name)"
}

@MainActor
@objc(EncoreCompatFixtureController)
final class FixtureController: UIViewController {
    private var report = ""
    private var didShare = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let (summary, text) = FixtureRunner.run()
        report = text

        let host = UIHostingController(rootView: FixtureView(summary: summary))
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didShare else { return }
        didShare = true
        perform(#selector(shareReport), with: nil, afterDelay: 0.8)
    }

    @objc func shareReport() {
        let share = UIActivityViewController(activityItems: [report], applicationActivities: nil)
        if let popover = share.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(share, animated: true)
    }
}
