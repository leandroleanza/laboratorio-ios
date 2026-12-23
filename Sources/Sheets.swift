import SwiftUI

struct NewRollSheet: View {
    @EnvironmentObject var store: LabStore
    @Environment(\.dismiss) private var dismiss

    @State private var size = 12
    @State private var family: Family? = nil
    @State private var camera = ""

    private var sizes: [Int] {
        let n = store.pendingFiles.count
        var s = [12, 24, 27, 36].filter { $0 <= n }
        if n <= 36 && !s.contains(n) { s.append(n) }
        return s.sorted()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("\(store.pendingFiles.count) foto in coda")
                    if !camera.isEmpty { Text("Fotocamera: \(camera)") }
                }
                Section("Rullino") {
                    Picker("Pose", selection: $size) {
                        ForEach(sizes, id: \.self) { Text("\($0)").tag($0) }
                    }
                    Picker("Pellicola", selection: $family) {
                        Text("Sorpresa").tag(Optional<Family>.none)
                        ForEach(Family.allCases) { f in
                            Text(f.title).tag(Optional(f))
                        }
                    }
                }
                Section {
                    Text("La pellicola esatta la sceglie il laboratorio. Le foto tornano a un'ora che non conosci, tra qualche ora e qualche giorno, con una notifica.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Nuovo rullino")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Consegna") {
                        store.createRoll(size: size, family: family)
                        dismiss()
                    }
                    .disabled(sizes.isEmpty)
                }
            }
            .onAppear {
                size = sizes.last ?? 12
                if let first = store.pendingFiles.first {
                    camera = LabStore.cameraName(for: first) ?? ""
                    if !camera.isEmpty { family = store.rememberedFamily(for: camera) }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("fast") private var fast = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Consegna rapida (1 minuto)", isOn: $fast)
                } footer: {
                    Text("Serve solo per provare l'app. Vale per i rullini che consegni da adesso.")
                }
                Section("Dove sono le foto") {
                    Text("Nell'app File, in \"Su iPhone\" > \"Laboratorio\": Originali, Sviluppate e Coda. Le copie sviluppate contengono i metadati della fotocamera originale.")
                        .font(.footnote)
                }
            }
            .navigationTitle("Impostazioni")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fatto") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }
}
