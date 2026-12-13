import SwiftUI

enum BronStatus {
    static func gelukt(_ bron: String) {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "source."+bron+".last")
        UserDefaults.standard.set("Geldig antwoord ontvangen", forKey: "source."+bron+".status")
    }
    static func fout(_ bron: String) {
        UserDefaults.standard.set("Laatste aanvraag mislukt", forKey: "source."+bron+".status")
    }
}

struct SourcePreferences: View {
    @AppStorage("source.github.enabled") private var github = true
    @AppStorage("source.apis.enabled") private var apis = true
    @AppStorage("source.github.status") private var githubStatus = "Nog niet geraadpleegd"
    @AppStorage("source.apis.status") private var apisStatus = "Nog niet geraadpleegd"
    @AppStorage("source.rdap.status") private var rdapStatus = "Nog niet geraadpleegd"
    @AppStorage("source.github.last") private var githubLast = 0.0
    @AppStorage("source.apis.last") private var apisLast = 0.0
    @AppStorage("source.rdap.last") private var rdapLast = 0.0

    var body: some View {
        List {
            Section("Actieve zoekbronnen") {
                Toggle("GitHub",isOn:$github).accessibilityIdentifier("githubEnabled")
                Toggle("APIs.guru",isOn:$apis).accessibilityIdentifier("apisEnabled")
            }
            Section("Broninformatie") {
                Text("GitHub").font(.headline)
                detail("Openbare softwareprojecten, repositorymetadata, licenties en activiteit.",githubStatus,githubLast,"https://github.com/")
                Text("APIs.guru").font(.headline)
                detail("Openbare API-catalogus en verwijzingen naar specificaties.",apisStatus,apisLast,"https://apis.guru/")
            }
            Section("Domeingegevens") {
                VStack(alignment:.leading,spacing:9) {
                    Label("RDAP",systemImage:"globe").font(.headline)
                    detail("Openbare domeinregistratie en registratiedatums.",rdapStatus,rdapLast,"https://rdap.org/")
                }.padding(.vertical,4)
            }
            Section("Verkeer en community") {
                Label("PolControl",systemImage:"car.fill").font(.headline)
                Text("Verkeerscentrum en GIPOD worden in PolControl geraadpleegd. Telegram, WhatsApp en Facebook zijn geen rechtstreekse zoekbronnen in OpenOSINT.")
                    .foregroundStyle(.secondary)
                Link("Open Verkeerscentrum",destination:URL(string:"https://www.verkeerscentrum.be/")!)
                Link("Open Hinder in kaart",destination:URL(string:"https://www.vlaanderen.be/geopunt/aan-de-slag/kaarttoepassingen/hinder-in-kaart")!)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .navigationTitle("Instellingen")
    }
    private func detail(_ description:String,_ status:String,_ last:Double,_ url:String) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(description).font(.subheadline).foregroundStyle(.secondary)
            Text(status).font(.subheadline)
            if last > 0 {
                Text("Laatste geldig antwoord: "+Date(timeIntervalSince1970:last).formatted(date:.abbreviated,time:.shortened))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let link = URL(string:url) { Link("Open bron",destination:link).font(.subheadline).buttonStyle(.borderless) }
        }
    }
}
