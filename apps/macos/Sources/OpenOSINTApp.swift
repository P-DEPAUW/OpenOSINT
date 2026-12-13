// OpenOSINT voor Mac: native schil rond de bestaande lokale OpenOSINT-server en Source Finder.
// Enkel passieve opzoekingen op domeinen en openbare bronnen; geen personen, e-mail of telefoon.
import SwiftUI

@main
struct OpenOSINTApp: App {
    var body: some Scene {
        WindowGroup("OpenOSINT") { ContentView().preferredColorScheme(.dark).tint(Kleur.accent).frame(minWidth: 900, minHeight: 620) }
    }
}

enum Kleur { static let accent = Color(red: 0.86, green: 0.78, blue: 0.62) }

enum Config {
    static let server = URL(string: ProcessInfo.processInfo.environment["OPENOSINT_SERVER"] ?? "http://127.0.0.1:8096")!
    // shortcut: vaste paden naar de featurebranch-worktree en de bestaande venv; na merge naar de hoofdrepo bijwerken.
    static let repo = ProcessInfo.processInfo.environment["OPENOSINT_REPO"] ?? "/Volumes/T9/Claude/work/openosint-sourcefinder"
    static let python = NSHomeDirectory() + "/Developer/OpenOSINT/.venv/bin/python"
    static let owen = URL(string: "http://127.0.0.1:1235/v1/chat/completions")!
    static let owenModel = "qwen3.5-9b-abliterated-mlx"
    static let onderwerpen = ["geocoding", "maps", "traffic", "weather", "transport", "satellite", "open data", "news", "images", "media", "archives", "environment"]
}

struct ContentView: View {
    enum Tab: String, CaseIterable, Identifiable { case domein = "Domein (passief)", bronnen = "Bronnen zoeken"; var id: Self { self } }
    @State private var tab: Tab? = .domein
    var body: some View {
        NavigationSplitView {
            List(Tab.allCases, selection: $tab) { t in
                Label { Text(t.rawValue) } icon: { Image(systemName: t == .domein ? "globe" : "books.vertical").foregroundStyle(Kleur.accent) }.font(.title3).tag(t)
                    .accessibilityIdentifier(t == .domein ? "tab-domein" : "tab-bronnen")
            }.navigationSplitViewColumnWidth(220)
        } detail: {
            switch tab ?? .domein {
            case .domein: DomeinView()
            case .bronnen: BronnenView()
            }
        }
    }
}

// MARK: Domein

struct Resultaat: Identifiable { let id = UUID(); let tool: String, bron: String, tekst: String, ok: Bool, tijd: Date }

enum Domein {
    /// Alleen een domeinnaam: geen e-mail, personen, telefoon of IP.
    static func geldig(_ s: String) -> Bool {
        s.range(of: #"^(?=.{4,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$"#, options: .regularExpression) != nil
    }
}

struct DomeinView: View {
    @State private var domein = "example.com"
    @State private var resultaten: [Resultaat] = []
    @State private var bezig = false
    @State private var owen: String?
    @State private var fout: String?
    private let tools = [("search_dns", "DNS — publieke resolvers"), ("search_rdap", "RDAP — officieel domeinregister")]

    var body: some View {
        Form {
            Section {
                TextField("Domein", text: $domein).font(.title2).accessibilityIdentifier("domein").onSubmit(zoek)
                HStack {
                    Button(bezig ? "Bezig…" : "Onderzoek passief", action: zoek).controlSize(.large).keyboardShortcut(.defaultAction)
                        .disabled(bezig).accessibilityIdentifier("zoekDomein")
                    if !resultaten.isEmpty {
                        Button("Samenvatten met Owen") { Task { await vatSamen() } }.controlSize(.large).disabled(bezig).accessibilityIdentifier("owen")
                    }
                }
                if let f = fout { Text(f).foregroundStyle(Kleur.accent).accessibilityIdentifier("fout") }
            } footer: { Text("Enkel passieve, openbare gegevens. Geen contact met het doel buiten DNS en het register.").foregroundStyle(.secondary) }

            if let o = owen { Section("Owen (lokaal)") { Text(o).font(.title3).textSelection(.enabled).accessibilityIdentifier("samenvatting") } }

            ForEach(resultaten) { r in
                Section {
                    Text(r.tekst).font(.system(.body, design: .monospaced)).textSelection(.enabled).accessibilityIdentifier("resultaat-\(r.tool)")
                } header: {
                    Text("\(r.bron) · \(r.tijd.formatted(.dateTime.hour().minute().second().locale(Locale(identifier: "nl_BE"))))\(r.ok ? "" : " · fout")")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Domein")
    }

    func zoek() {
        let d = domein.trimmingCharacters(in: .whitespaces).lowercased()
        guard Domein.geldig(d) else { fout = "Geef een domeinnaam, bv. example.com (geen e-mail, persoon of telefoon)."; return }
        fout = nil; owen = nil; bezig = true
        Task {
            var nieuw: [Resultaat] = []
            for (tool, bron) in tools {
                var req = URLRequest(url: Config.server.appending(path: "api/run/\(tool)"), timeoutInterval: 90)
                req.httpMethod = "POST"; req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                req.httpBody = try? JSONSerialization.data(withJSONObject: ["input": d])
                do {
                    let (data, resp) = try await URLSession.shared.data(for: req)
                    let j = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                    let ok = (resp as? HTTPURLResponse)?.statusCode == 200 && j?["status"] as? String == "ok"
                    nieuw.append(.init(tool: tool, bron: bron, tekst: j?["output"] as? String ?? "Geen uitvoer", ok: ok, tijd: Date()))
                } catch {
                    nieuw.append(.init(tool: tool, bron: bron, tekst: "OpenOSINT-server niet bereikbaar op \(Config.server.absoluteString).", ok: false, tijd: Date()))
                }
            }
            resultaten = nieuw; bezig = false
        }
    }

    /// Vaste samenvatting zonder model: de kernregels letterlijk uit de resultaten.
    func vast() -> String {
        let regels = resultaten.filter(\.ok).flatMap { $0.tekst.split(separator: "\n") }.map(String.init)
        let keep = regels.filter { $0.hasPrefix("[+]") || $0.hasPrefix("[DNS] A:") || $0.hasPrefix("[DNS] NS:") }
        return keep.map { $0.replacingOccurrences(of: "[+] ", with: "").replacingOccurrences(of: "[DNS] ", with: "") }.joined(separator: "\n")
    }

    func vatSamen() async {
        bezig = true; defer { bezig = false }
        let bron = resultaten.filter(\.ok).map { "[\($0.bron)]\n\($0.tekst)" }.joined(separator: "\n\n")
        guard !bron.isEmpty else { owen = "Geen geldige resultaten om samen te vatten."; return }
        let prompt = "Vat deze passieve OSINT-resultaten over een domein samen in hoogstens drie korte Nederlandse zinnen. Gebruik enkel deze gegevens en schrijf namen voluit zoals in de gegevens, zonder afkortingen; voeg niets toe.\n\n" + bron
        let antwoord = await Owen.vraag(prompt)
        guard let antwoord else { owen = "\(vast())\n(Owen niet bereikbaar.)"; return }
        let vreemd = Controle.verzonnen(antwoord, bron: prompt)
        owen = vreemd.isEmpty ? antwoord : "\(vast())\n(Owen-tekst niet gebruikt: bevatte \(vreemd.joined(separator: ", ")), niet letterlijk in de resultaten.)"
    }
}

// MARK: Bronnen (Source Finder)

struct Bron: Identifiable, Decodable {
    var id: String { url }
    let source: String, name: String, url: String
    let license: String?, stars: Int?, days_since_push: Int?, updated: String?, verified: String
}
private struct FinderUitvoer: Decodable { let current: [Bron]; let errors: [String]; let note: String; let history: [Historiek] }
private struct Historiek: Decodable { let checked: String }

struct BronnenView: View {
    @State private var onderwerp = "geocoding"
    @State private var bronnen: [Bron] = []
    @State private var fouten: [String] = []
    @State private var noot: String?
    @State private var bewaard = 0
    @State private var bezig = false

    var body: some View {
        Form {
            Section {
                Picker("Onderwerp", selection: $onderwerp) { ForEach(Config.onderwerpen, id: \.self) { Text($0) } }
                    .font(.title3).accessibilityIdentifier("onderwerp")
                Button(bezig ? "Bezig…" : "Zoek openbare bronnen", action: zoek).controlSize(.large).disabled(bezig).accessibilityIdentifier("zoekBronnen")
                if !fouten.isEmpty { Text(fouten.joined(separator: " · ")).foregroundStyle(Kleur.accent).accessibilityIdentifier("bronFout") }
            } footer: {
                Text(noot ?? "Bronnen: GitHub-zoekopdracht en APIs.guru-catalogus. Enkel openbare software-onderwerpen.").foregroundStyle(.secondary)
            }
            if !bronnen.isEmpty {
                Section {
                    Text("\(bronnen.count) bronnen · \(bewaard) metingen bewaard").font(.headline).accessibilityIdentifier("bronTeller")
                    ForEach(bronnen) { b in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(b.name).font(.title3.bold())
                                Spacer()
                                Link("Open", destination: URL(string: b.url)!)
                            }
                            Text(feiten(b)).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Bronnen zoeken")
    }

    func feiten(_ b: Bron) -> String {
        var f = [b.source, "licentie: \(b.license ?? "onbekend")", "prijs: onbekend"]
        if let s = b.stars { f.append("\(s) sterren") }
        if let d = b.days_since_push { f.append("laatste wijziging \(d) dagen geleden") }
        if let u = b.updated { f.append("bijgewerkt \(u.prefix(10))") }
        f.append(b.verified == "specification with operations" ? "API-specificatie gecontroleerd" : "enkel metadata")
        return f.joined(separator: " · ")
    }

    func zoek() {
        bezig = true; fouten = []
        let topic = onderwerp
        Task.detached {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: Config.python)
            p.arguments = ["-I", "-c", "import sys,json; sys.path.insert(0, sys.argv[1]); from openosint.source_finder import discover; print(json.dumps(discover(sys.argv[2])))", Config.repo, topic]
            let uit = Pipe(); p.standardOutput = uit; p.standardError = Pipe()
            var resultaat: FinderUitvoer?
            do { try p.run(); let data = uit.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); resultaat = try? JSONDecoder().decode(FinderUitvoer.self, from: data) } catch {}
            await MainActor.run {
                if let r = resultaat { bronnen = r.current; fouten = r.errors; noot = r.note; bewaard = r.history.count }
                else { fouten = ["Source Finder kon niet starten (\(Config.python))"] }
                bezig = false
            }
        }
    }
}

// MARK: Owen

enum Owen {
    static func vraag(_ prompt: String) async -> String? {
        var req = URLRequest(url: Config.owen, timeoutInterval: 120)
        req.httpMethod = "POST"; req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["model": Config.owenModel, "temperature": 0.1, "max_tokens": 400,
            "messages": [["role": "system", "content": "/no_think Je bent Owen. Antwoord kort in het Nederlands."], ["role": "user", "content": prompt]]])
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let t = ((j["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"] as? String else { return nil }
        let schoon = t.replacingOccurrences(of: "(?s)<think>.*?</think>", with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        return schoon.isEmpty ? nil : schoon
    }
}

enum Controle {
    /// Zelfde regel als PolControl: getallen en namen (hoofdletter midden in zin) moeten letterlijk in de bron staan.
    static func verzonnen(_ antwoord: String, bron: String) -> [String] {
        let b = Set(bron.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
        var vreemd: [String] = []
        for zin in antwoord.components(separatedBy: CharacterSet(charactersIn: ".!?\n:;")) {
            let woorden = zin.split { !$0.isLetter && !$0.isNumber }.map(String.init)
            for (i, w) in woorden.enumerated() where w.contains(where: \.isNumber) || (i > 0 && w.first!.isUppercase) {
                if !b.contains(w.lowercased()) { vreemd.append(w) }
            }
        }
        return vreemd
    }
}
