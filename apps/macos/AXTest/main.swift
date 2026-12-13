// Gebruik (scherm ontgrendeld, Toegankelijkheid toegestaan): swiftc main.swift -o /tmp/axtest && /tmp/axtest <pad>/OpenOSINT.app <uitvoermap>
// Test-driver: bedient de echte app via macOS-toegankelijkheid (zoals VoiceOver).
import ApplicationServices
import AppKit

func attr(_ e: AXUIElement, _ a: String) -> AnyObject? { var v: AnyObject?; AXUIElementCopyAttributeValue(e, a as CFString, &v); return v }
func zoek(_ e: AXUIElement, _ id: String, diepte: Int = 0) -> AXUIElement? {
    if attr(e, "AXIdentifier") as? String == id { return e }
    guard diepte < 40, let kids = attr(e, "AXChildren") as? [AXUIElement] else { return nil }
    for k in kids { if let f = zoek(k, id, diepte: diepte + 1) { return f } }
    return nil
}
func wacht(_ app: AXUIElement, _ id: String, _ s: Double) -> AXUIElement? {
    let eind = Date().addingTimeInterval(s)
    while Date() < eind { if let e = zoek(app, id) { return e }; Thread.sleep(forTimeInterval: 1) }
    return nil
}
func tekst(_ e: AXUIElement) -> String { (attr(e, "AXValue") as? String) ?? (attr(e, "AXDescription") as? String) ?? (attr(e, "AXTitle") as? String) ?? "" }
func druk(_ app: AXUIElement, _ id: String) { guard let b = wacht(app, id, 10) else { print("FAIL knop \(id)"); exit(1) }; AXUIElementPerformAction(b, kAXPressAction as CFString) }
func typ(_ app: AXUIElement, _ id: String, _ s: String) {
    guard let v = wacht(app, id, 20) else { print("FAIL veld \(id)"); exit(1) }
    AXUIElementSetAttributeValue(v, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    AXUIElementSetAttributeValue(v, kAXValueAttribute as CFString, s as CFString)
    AXUIElementPerformAction(v, "AXConfirm" as CFString)
}
func foto(_ pid: pid_t, _ pad: String) {
    let lijst = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as! [[String: Any]]
    if let w = lijst.first(where: { $0[kCGWindowOwnerPID as String] as? pid_t == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }), let id = w[kCGWindowNumber as String] as? Int {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", "-o", "-l\(id)", pad]; try? p.run(); p.waitUntilExit()
    }
}
func stop(_ m: String) -> Never { print("FAIL", m); exit(1) }

guard AXIsProcessTrusted() else { stop("geen toegankelijkheidsrecht") }
let pad = CommandLine.arguments[1], uit = CommandLine.arguments[2]
let run = NSRunningApplication.runningApplications(withBundleIdentifier: "be.depauw.OpenOSINT").first ?? {
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = [pad]; try? p.run(); p.waitUntilExit()
    Thread.sleep(forTimeInterval: 4); return NSRunningApplication.runningApplications(withBundleIdentifier: "be.depauw.OpenOSINT").first!
}()
let app = AXUIElementCreateApplication(run.processIdentifier)

// 1. Persoonsgegevens geweigerd
typ(app, "domein", "iemand@example.com"); druk(app, "zoekDomein")
guard let f = wacht(app, "fout", 5) else { stop("e-mail niet geweigerd") }
print("WEIGERT:", tekst(f))
// 2. Passieve test example.com
typ(app, "domein", "example.com"); druk(app, "zoekDomein")
guard let dns = wacht(app, "resultaat-search_dns", 90), let rdap = wacht(app, "resultaat-search_rdap", 30) else { stop("geen resultaten") }
let d = tekst(dns), r = tekst(rdap)
guard d.contains("NS:"), r.contains("Internet Assigned Numbers Authority") else { stop("inhoud: \(d.prefix(80)) | \(r.prefix(80))") }
print("DNS:", d.split(separator: "\n").prefix(3).joined(separator: " / ")); print("RDAP:", r.split(separator: "\n").dropFirst(2).prefix(2).joined(separator: " / "))
Thread.sleep(forTimeInterval: 1); foto(run.processIdentifier, uit + "/1-domein.png")
// 3. Owen
druk(app, "owen")
guard let s = wacht(app, "samenvatting", 150) else { stop("geen Owen") }
print("OWEN:", tekst(s)); foto(run.processIdentifier, uit + "/2-owen.png")
// 4. Source Finder
guard var rij = wacht(app, "tab-bronnen", 5) else { stop("tab bronnen") }
for _ in 0..<6 where attr(rij, "AXRole") as? String != "AXRow" { if let p = attr(rij, "AXParent") { rij = p as! AXUIElement } }
AXUIElementSetAttributeValue(rij, kAXSelectedAttribute as CFString, kCFBooleanTrue)
druk(app, "zoekBronnen")
guard let t = wacht(app, "bronTeller", 120) else { stop("geen bronnen: \(wacht(app, "bronFout", 1).map(tekst) ?? "")") }
print("BRONNEN:", tekst(t)); Thread.sleep(forTimeInterval: 1); foto(run.processIdentifier, uit + "/3-bronnen.png")
run.terminate()
print("OK")
