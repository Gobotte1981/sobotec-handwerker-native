import SwiftUI
import SwiftData

@Model final class Kunde {
 var name: String
 var adresse: String
 var telefon: String
 var email: String
 @Relationship(deleteRule: .nullify, inverse: \Auftrag.kunde) var auftraege: [Auftrag] = []
 init(name: String, adresse: String = "", telefon: String = "", email: String = "") {
 self.name = name; self.adresse = adresse; self.telefon = telefon; self.email = email
 }
}
enum AuftragStatus: String, Codable, CaseIterable {
 case offen = "Offen", inArbeit = "In Arbeit", abgeschlossen = "Abgeschlossen", abgerechnet = "Abgerechnet"
}
@Model final class Auftrag {
 var titel: String
 var details: String
 var statusRaw: String
 var erstelltAm: Date
 var kunde: Kunde?
 @Relationship(deleteRule: .cascade, inverse: \Arbeitsbericht.auftrag) var berichte: [Arbeitsbericht] = []
 @Relationship(deleteRule: .nullify, inverse: \Rechnung.auftrag) var rechnungen: [Rechnung] = []
 var status: AuftragStatus {
 get { AuftragStatus(rawValue: statusRaw) ?? .offen }
 set { statusRaw = newValue.rawValue }
 }
 init(titel: String, details: String = "", status: AuftragStatus = .offen, kunde: Kunde? = nil) {
 self.titel = titel; self.details = details; self.statusRaw = status.rawValue; self.erstelltAm = .now; self.kunde = kunde
 }
}
@Model final class Arbeitsbericht {
 var datum: Date
 var taetigkeit: String
 var stunden: Double
 var material: String
 var materialKosten: Double
 var auftrag: Auftrag?
 init(datum: Date = .now, taetigkeit: String, stunden: Double, material: String = "", materialKosten: Double = 0, auftrag: Auftrag? = nil) {
 self.datum = datum; self.taetigkeit = taetigkeit; self.stunden = stunden; self.material = material; self.materialKosten = materialKosten; self.auftrag = auftrag
 }
}
@Model final class Rechnung {
 var nummer: String
 var datum: Date
 var stundensatz: Double
 var bezahlt: Bool
 var bezahltAm: Date?
 var auftrag: Auftrag?
 var stunden: Double
 var materialKosten: Double
 var netto: Double { stunden * stundensatz + materialKosten }
 var brutto: Double { netto * 1.19 }
 init(nummer: String, datum: Date = .now, stundensatz: Double = 55, bezahlt: Bool = false, auftrag: Auftrag? = nil) {
 self.nummer = nummer; self.datum = datum; self.stundensatz = stundensatz; self.bezahlt = bezahlt; self.auftrag = auftrag
 self.stunden = auftrag?.berichte.reduce(0) { $0 + $1.stunden } ?? 0
 self.materialKosten = auftrag?.berichte.reduce(0) { $0 + $1.materialKosten } ?? 0
 }
}
@main struct SobotecApp: App {
 var body: some Scene {
 WindowGroup { Home().preferredColorScheme(.dark).tint(.red) }
 .modelContainer(for: [Kunde.self, Auftrag.self, Arbeitsbericht.self, Rechnung.self])
 }
}
struct Home: View {
 @Environment(\.modelContext) private var db
 @Query private var kunden: [Kunde]
 @Query private var auftraege: [Auftrag]
 @Query private var berichte: [Arbeitsbericht]
 @Query private var rechnungen: [Rechnung]
 @State private var fehler = ""
 var body: some View {
 TabView {
 NavigationStack {
 ScrollView {
 VStack(alignment: .leading, spacing: 16) {
 Text("SOBOTEC").font(.largeTitle.bold()).foregroundStyle(.red)
 Text("Allround Dienstleistungen").foregroundStyle(.secondary)
 tile("Offene Aufträge", "\(auftraege.filter { $0.status == .offen }.count)", "hammer")
 tile("Kunden", "\(kunden.count)", "person.2")
 tile("Arbeitsberichte", "\(berichte.count)", "doc.text")
 tile("Offene Rechnungen", rechnungen.filter { !$0.bezahlt }.reduce(0) { $0 + $1.brutto }.formatted(.currency(code: "EUR")), "eurosign.circle")
 }.padding()
 }.navigationTitle("Übersicht")
 }.tabItem { Label("Start", systemImage: "house") }
 NavigationStack {
 List {
 ForEach(auftraege) { a in NavigationLink { AuftragEditor(a: a, kunden: kunden) } label: { VStack(alignment: .leading) { Text(a.titel); Text(a.statusRaw).font(.caption).foregroundStyle(.secondary) } } }
 .onDelete { offsets in for i in offsets { db.delete(auftraege[i]) }; save() }
 }.navigationTitle("Aufträge").toolbar { Button { db.insert(Auftrag(titel: "Neuer Auftrag")); save() } label: { Image(systemName: "plus") } }
 }.tabItem { Label("Aufträge", systemImage: "hammer") }
 NavigationStack {
 List {
 ForEach(berichte) { b in NavigationLink { BerichtEditor(b: b, auftraege: auftraege) } label: { Text(b.taetigkeit) } }
 .onDelete { offsets in for i in offsets { db.delete(berichte[i]) }; save() }
 }.navigationTitle("Arbeitsberichte").toolbar { Button { db.insert(Arbeitsbericht(taetigkeit: "Neuer Bericht", stunden: 0)); save() } label: { Image(systemName: "plus") } }
 }.tabItem { Label("Berichte", systemImage: "doc.text") }
 NavigationStack {
 List {
 ForEach(rechnungen) { r in NavigationLink { RechnungEditor(r: r, auftraege: auftraege) } label: { VStack(alignment: .leading) { Text(r.nummer); Text(r.brutto.formatted(.currency(code: "EUR"))) } } }
 .onDelete { offsets in for i in offsets { db.delete(rechnungen[i]) }; save() }
 }.navigationTitle("Rechnungen").toolbar { Button { db.insert(Rechnung(nummer: "ENTWURF-" + String(UUID().uuidString.prefix(8)))); save() } label: { Image(systemName: "plus") } }
 }.tabItem { Label("Rechnungen", systemImage: "eurosign.circle") }
 NavigationStack {
 List {
 ForEach(kunden) { k in NavigationLink { KundeEditor(k: k) } label: { Text(k.name) } }
 .onDelete { offsets in for i in offsets { db.delete(kunden[i]) }; save() }
 }.navigationTitle("Kunden").toolbar { Button { db.insert(Kunde(name: "Neuer Kunde")); save() } label: { Image(systemName: "plus") } }
 }.tabItem { Label("Kunden", systemImage: "person.2") }
 }.alert("Speicherfehler", isPresented: Binding(get: { !fehler.isEmpty }, set: { if !$0 { fehler = "" } })) { Button("OK") { fehler = "" } } message: { Text(fehler) }
 }
 func save() { do { try db.save() } catch { fehler = error.localizedDescription } }
 func tile(_ title: String, _ value: String, _ icon: String) -> some View {
 HStack { Image(systemName: icon).font(.title2).foregroundStyle(.red); VStack(alignment: .leading) { Text(title).foregroundStyle(.secondary); Text(value).font(.title.bold()) }; Spacer() }.padding().background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
 }
}
struct KundeEditor: View {
 @Bindable var k: Kunde
 var body: some View { Form { TextField("Name", text: $k.name); TextField("Adresse", text: $k.adresse); TextField("Telefon", text: $k.telefon); TextField("E-Mail", text: $k.email) }.navigationTitle("Kunde") }
}
struct AuftragEditor: View {
 @Bindable var a: Auftrag
 var kunden: [Kunde]
 var body: some View { Form {
 TextField("Titel", text: $a.titel); TextField("Details", text: $a.details, axis: .vertical)
 Picker("Status", selection: $a.statusRaw) { ForEach(AuftragStatus.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) } }
 Picker("Kunde", selection: $a.kunde) { Text("Keiner").tag(nil as Kunde?); ForEach(kunden) { Text($0.name).tag(Optional($0)) } }
 }.navigationTitle("Auftrag") }
}
struct BerichtEditor: View {
 @Bindable var b: Arbeitsbericht
 var auftraege: [Auftrag]
 var body: some View { Form {
 DatePicker("Datum", selection: $b.datum, displayedComponents: .date)
 TextField("Tätigkeit", text: $b.taetigkeit, axis: .vertical)
 TextField("Stunden", value: $b.stunden, format: .number).keyboardType(.decimalPad)
 TextField("Material", text: $b.material)
 TextField("Materialkosten", value: $b.materialKosten, format: .number).keyboardType(.decimalPad)
 Picker("Auftrag", selection: $b.auftrag) { Text("Keiner").tag(nil as Auftrag?); ForEach(auftraege) { Text($0.titel).tag(Optional($0)) } }
 }.navigationTitle("Arbeitsbericht") }
}
struct RechnungEditor: View {
 @Bindable var r: Rechnung
 var auftraege: [Auftrag]
 var body: some View { Form {
 TextField("Nummer", text: $r.nummer)
 DatePicker("Datum", selection: $r.datum, displayedComponents: .date)
 Picker("Auftrag", selection: $r.auftrag) { Text("Keiner").tag(nil as Auftrag?); ForEach(auftraege) { Text($0.titel).tag(Optional($0)) } }
 Button("Berichtsdaten übernehmen") { r.stunden = r.auftrag?.berichte.reduce(0) { $0 + $1.stunden } ?? 0; r.materialKosten = r.auftrag?.berichte.reduce(0) { $0 + $1.materialKosten } ?? 0 }
 TextField("Stunden", value: $r.stunden, format: .number)
 TextField("Stundensatz", value: $r.stundensatz, format: .number)
 TextField("Materialkosten", value: $r.materialKosten, format: .number)
 LabeledContent("Netto", value: r.netto.formatted(.currency(code: "EUR")))
 LabeledContent("Brutto (19 %)", value: r.brutto.formatted(.currency(code: "EUR")))
 Toggle("Bezahlt", isOn: $r.bezahlt).onChange(of: r.bezahlt) { _, value in r.bezahltAm = value ? .now : nil }
 }.navigationTitle("Rechnungsentwurf") }
}
