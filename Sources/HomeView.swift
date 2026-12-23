import SwiftUI
import PhotosUI

struct Selection: Identifiable {
    let roll: Roll
    let reopen: Bool
    var id: Int { roll.id }
}

struct HomeView: View {
    @EnvironmentObject var store: LabStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var picked: [PhotosPickerItem] = []
    @State private var showFiles = false
    @State private var showNewRoll = false
    @State private var showSettings = false
    @State private var selection: Selection?

    private let tick = Timer.publish(every: 20, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    queueCard
                    labSection
                    archiveSection
                }
                .padding(20)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showNewRoll) { NewRollSheet() }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .fullScreenCover(item: $selection) { s in
            EnvelopeView(roll: s.roll, alreadyOpen: s.reopen)
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { store.addFiles(urls) }
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            Task {
                await store.addPhotos(items)
                picked = []
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.checkDeliveries() }
        }
        .onReceive(tick) { _ in store.checkDeliveries() }
        .onAppear {
            if SelfTest.active { store.runSelfTest() }
            store.checkDeliveries()
        }
        .task {
            guard let n = SelfTest.openRoll else { return }
            for _ in 0..<80 {
                if let r = store.rolls.first(where: { $0.id == n && $0.developed }) {
                    selection = Selection(roll: r, reopen: true)
                    break
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("LABORATORIO")
                    .font(Theme.mono(14).weight(.semibold))
                    .tracking(5)
                    .foregroundStyle(Theme.ink)
                Text("Sviluppo e stampa")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape").font(.title3).foregroundStyle(Theme.muted)
            }
        }
    }

    private var queueCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Da sviluppare").font(.headline).foregroundStyle(Theme.ink)
            Text(store.pendingFiles.isEmpty ? "Nessuna foto in coda." : "\(store.pendingFiles.count) foto in coda.")
                .font(.subheadline).foregroundStyle(Theme.muted)
            HStack(spacing: 10) {
                PhotosPicker(selection: $picked, matching: .images) {
                    chip("Dal telefono", "photo.on.rectangle")
                }
                Button { showFiles = true } label: { chip("Dai File", "folder") }
            }
            if store.importing { ProgressView().tint(Theme.ink) }
            if let note = store.importedNote {
                Text(note).font(.footnote).foregroundStyle(Theme.muted)
            }
            Button { showNewRoll = true } label: {
                Text("Prepara un rullino")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(store.pendingFiles.isEmpty ? Theme.panel : Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(.white)
            }
            .disabled(store.pendingFiles.isEmpty)
        }
        .padding(16)
        .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
    }

    private func chip(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Theme.panel, in: Capsule())
            .foregroundStyle(Theme.ink)
    }

    @ViewBuilder private var labSection: some View {
        let ready = store.readyRolls
        let due = store.dueRolls
        if !ready.isEmpty || !due.isEmpty || store.waitingCount > 0 {
            VStack(alignment: .leading, spacing: 14) {
                Text("Dal laboratorio").font(.headline).foregroundStyle(Theme.ink)
                ForEach(due) { roll in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Rullino \(roll.number) · sviluppo in corso…")
                            .font(.subheadline).foregroundStyle(Theme.ink)
                        ProgressView(value: store.developing[roll.id] ?? 0).tint(Theme.accent)
                    }
                    .padding(14)
                    .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
                }
                ForEach(ready) { roll in
                    Button { selection = Selection(roll: roll, reopen: false) } label: {
                        EnvelopeArt(roll: roll)
                            .frame(height: 190)
                            .allowsHitTesting(false)
                    }
                    .buttonStyle(.plain)
                }
                if store.waitingCount > 0 {
                    Text(store.waitingCount == 1 ? "1 rullino in lavorazione." : "\(store.waitingCount) rullini in lavorazione.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    @ViewBuilder private var archiveSection: some View {
        let archive = store.archivedRolls
        if !archive.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Archivio").font(.headline).foregroundStyle(Theme.ink)
                ForEach(archive) { roll in
                    Button { selection = Selection(roll: roll, reopen: true) } label: {
                        HStack {
                            Text("Rullino \(roll.number)").foregroundStyle(Theme.ink)
                            Spacer()
                            Text("\(Films.byID(roll.filmID).name) · \(roll.prints.count) pose")
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                        .padding(14)
                        .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
