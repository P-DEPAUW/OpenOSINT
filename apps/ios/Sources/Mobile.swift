import SwiftUI
@main struct Mobile:App {
 var body:some Scene {
 WindowGroup {
  TabView {
   NavigationStack { BronnenView() }.tabItem {Label("Bronnen",systemImage:"books.vertical")}
   NavigationStack { Register() }.tabItem {Label("Domein",systemImage:"globe")}
   NavigationStack { SourcePreferences() }.tabItem {Label("Instellingen",systemImage:"gearshape")}
  }.preferredColorScheme(.dark).tint(.cyan)
 }
 }
}
enum Kleur { static let accent = Color.cyan }
enum Config {
    static let onderwerpen = ["geocoding", "maps", "traffic", "weather", "transport", "satellite", "open data", "news", "images", "media", "archives", "environment"]
}
enum Domein {
    /// Alleen een domeinnaam: geen e-mail, personen, telefoon of IP.
    static func geldig(_ s: String) -> Bool {
        s.range(of: #"^(?=.{4,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$"#, options: .regularExpression) != nil
    }
}
struct Bron: Identifiable, Codable {
    var id: String { url }
    let source: String, name: String, url: String
    let license: String?, stars: Int?, days_since_push: Int?, updated: String?, verified: String
}
struct BronnenView: View {
    @AppStorage("source.github.enabled") private var githubEnabled = true
    @AppStorage("source.apis.enabled") private var apisEnabled = true
    @State private var onderwerp = "geocoding"
    @State private var bronnen: [Bron] = []
    @State private var fouten: [String] = []
    @State private var noot: String?
    @State private var bewaard = 0
    @State private var bezig = false

    var body: some View {
        Form {
            Section {
                ScanGlobe(searching: bezig)
                    .listRowBackground(Color.black)
            }
            Section {
                Picker("Onderwerp", selection: $onderwerp) { ForEach(Config.onderwerpen, id: \.self) { Text($0) } }
                    .font(.title3).accessibilityIdentifier("onderwerp").disabled(bezig).onChange(of:onderwerp) { bronnen=[]; fouten=[]; noot=nil }
                Button(bezig ? "Bezig…" : "Zoek openbare bronnen", action: zoek).controlSize(.large).disabled(bezig || (!githubEnabled && !apisEnabled)).accessibilityIdentifier("zoekBronnen")
                if !fouten.isEmpty { Text(fouten.joined(separator: " · ")).foregroundStyle(Kleur.accent).accessibilityIdentifier("bronFout") }
            } footer: {
                Text(noot ?? "Bronnen: GitHub-zoekopdracht en APIs.guru-catalogus. Enkel openbare software-onderwerpen.").foregroundStyle(.secondary)
            }
            if !bronnen.isEmpty {
                Section {
                    Text("\(bronnen.count) bronnen · \(bewaard) zoekopdrachten").font(.headline).accessibilityIdentifier("bronTeller")
                    ForEach(bronnen) { b in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(b.name).font(.title3.bold())
                                Spacer()
                                if let u=URL(string:b.url),u.scheme=="https" { Link("Open",destination:u) }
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
        .scrollContentBackground(.hidden)
        .background(Color.black)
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
        let topic = onderwerp
        bezig=true; fouten=[]; bronnen=[]
        Task {
            defer { bezig=false }
            var items=[Bron]()
            if githubEnabled { do {
                let j=try await fetch("https://api.github.com/search/repositories?q="+topic+" archived:false&sort=stars&per_page=5")
                guard let repos=j["items"] as? [[String:Any]] else {throw URLError(.cannotParseResponse)}
                for r in repos {
                    guard let n=r["full_name"] as? String,let u=r["html_url"] as? String,u.hasPrefix("https://github.com/") else {continue}
                    items.append(Bron(source:"GitHub",name:n,url:u,license:(r["license"] as? [String:Any])?["spdx_id"] as? String,stars:r["stargazers_count"] as? Int,days_since_push:nil,updated:r["pushed_at"] as? String,verified:"repository metadata"))
                }
                BronStatus.gelukt("github")
            } catch { BronStatus.fout("github"); fouten.append("GitHub tijdelijk niet beschikbaar") } }
            if apisEnabled { do {
                let j=try await fetch("https://api.apis.guru/v2/list.json")
                for k in j.keys.sorted() {
                    guard let r=j[k] as? [String:Any],let v=r["preferred"] as? String,let versions=r["versions"] as? [String:[String:Any]],let a=versions[v],let info=a["info"] as? [String:Any],let n=info["title"] as? String, (k+" "+n).lowercased().contains(topic=="geocoding" ? "geocod":topic),let u=a["swaggerUrl"] as? String,u.hasPrefix("https://api.apis.guru/v2/specs/") else {continue}
                    items.append(Bron(source:"APIs.guru",name:n,url:u,license:(info["license"] as? [String:Any])?["name"] as? String,stars:nil,days_since_push:nil,updated:a["updated"] as? String,verified:"catalog metadata"))
                    if items.count>=10 {break}
                }
                BronStatus.gelukt("apis")
            } catch {BronStatus.fout("apis"); fouten.append("APIs.guru tijdelijk niet beschikbaar")} }
            guard onderwerp==topic else{return}
            let defaults=UserDefaults.standard
            if !items.isEmpty {
                defaults.set(try? JSONEncoder().encode(items),forKey:topic)
                defaults.set(Date(),forKey:topic+"Date")
            } else if !fouten.isEmpty,let data=defaults.data(forKey:topic),let date=defaults.object(forKey:topic+"Date") as? Date {
                items=(try? JSONDecoder().decode([Bron].self,from:data)) ?? []
                fouten.append("Bewaard op "+date.formatted())
            }
            bewaard=defaults.integer(forKey:"count")+1; defaults.set(bewaard,forKey:"count")
            bronnen=items
            noot=items.isEmpty ? "Geen resultaten voor "+topic : "Resultaten voor "+topic+" · beschikbaarheid niet getest"
        }
    }
}
func fetch(_ s:String) async throws -> [String:Any] {
 #if DEBUG
 // Only the UI test slows the actual network request so the scan is observable.
 if ProcessInfo.processInfo.environment["OPENOSINT_UI_TEST_CAPTURE"] == "1" {
  try await Task.sleep(for: .seconds(3))
 }
 #endif
 guard let u=URL(string:s) else {throw URLError(.badURL)}
 let (data,r)=try await URLSession.shared.data(for:URLRequest(url:u,timeoutInterval:18))
 guard (r as? HTTPURLResponse)?.statusCode==200,let j=try JSONSerialization.jsonObject(with:data) as? [String:Any] else {throw URLError(.badServerResponse)}
 return j
}
struct Register:View {
 @State var domain=""
 @State var result=""
 @State var busy=false
 var body:some View {
 Form {
  Section {
   ScanGlobe(searching: busy).listRowBackground(Color.black)
  }
  Section {
   TextField("example.com",text:$domain).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("domain")
   Button("Opzoeken"){
    let d=domain.lowercased().trimmingCharacters(in:.whitespaces)
    guard Domein.geldig(d) else {result="Vul een geldige domeinnaam in";return}
    busy=true;result="Register raadplegen…"
    Task {
     defer {busy=false}
     do {
      let j=try await fetch("https://rdap.org/domain/"+d)
      guard let name=j["ldhName"] as? String,name.lowercased()==d else {throw URLError(.badServerResponse)}
      let events=j["events"] as? [[String:Any]] ?? []
      let lines=events.compactMap { e -> String? in
       guard let key=e["eventAction"] as? String,let date=e["eventDate"] as? String,let label=["registration":"Geregistreerd","expiration":"Vervalt","last changed":"Gewijzigd"][key] else{return nil}
       return label+" "+String(date.prefix(10))
      }
      result=([name.lowercased()]+lines).joined(separator:"\n")
      BronStatus.gelukt("rdap")
     } catch {BronStatus.fout("rdap"); result="Geen registergegevens beschikbaar voor "+d}
    }
   }.disabled(busy)
  } header:{Text("Publiek domeinregister")} footer:{Text("Alleen de ingevoerde openbare domeinnaam gaat via rdap.org naar het register.")}
  Text(result).accessibilityIdentifier("register").textSelection(.enabled)
 }.scrollContentBackground(.hidden).background(Color.black).navigationTitle("Domein")
 }
}
