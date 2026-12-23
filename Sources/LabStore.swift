import SwiftUI
import UserNotifications
import PhotosUI
import ImageIO
import UniformTypeIdentifiers

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

@MainActor
final class LabStore: ObservableObject {
    @Published private(set) var rolls: [Roll] = []
    @Published private(set) var pendingFiles: [URL] = []
    @Published var developing: [Int: Double] = [:]
    @Published var importing = false
    @Published var importedNote: String?

    private let fm = FileManager.default
    private let docs: URL
    private let dataURL: URL
    private var isDeveloping = false

    var coda: URL { docs.appendingPathComponent("Coda") }
    var originali: URL { docs.appendingPathComponent("Originali") }
    var sviluppate: URL { docs.appendingPathComponent("Sviluppate") }

    init() {
        docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? fm.createDirectory(at: support, withIntermediateDirectories: true)
        dataURL = support.appendingPathComponent("rolls.json")
        for dir in [coda, originali, sviluppate] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        if let data = try? Data(contentsOf: dataURL),
           let decoded = try? JSONDecoder().decode([Roll].self, from: data) {
            rolls = decoded
        }
        refreshPending()
    }

    // MARK: - Archivio

    private func save() {
        if let data = try? JSONEncoder().encode(rolls) {
            try? data.write(to: dataURL, options: .atomic)
        }
    }

    func refreshPending() {
        let items = (try? fm.contentsOfDirectory(at: coda, includingPropertiesForKeys: nil,
                                                 options: [.skipsHiddenFiles])) ?? []
        pendingFiles = items.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func printURL(_ roll: Roll, _ index: Int) -> URL {
        sviluppate.appendingPathComponent(roll.folderName).appendingPathComponent(roll.prints[index])
    }

    var waitingCount: Int { rolls.filter { !$0.developed && $0.deliverAt > Date() }.count }
    var readyRolls: [Roll] { rolls.filter { $0.developed && !$0.opened } }
    var archivedRolls: [Roll] { rolls.filter { $0.developed && $0.opened }.reversed() }
    var dueRolls: [Roll] { rolls.filter { !$0.developed && $0.deliverAt <= Date() } }

    // MARK: - Importazione

    private func newName(ext: String) -> String {
        "\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4)).\(ext)"
    }

    func addPhotos(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        importing = true
        var added = 0
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
            let url = coda.appendingPathComponent(newName(ext: ext))
            if (try? data.write(to: url)) != nil { added += 1 }
        }
        importing = false
        importedNote = added == items.count ? "\(added) foto in coda" : "\(added) foto su \(items.count) importate"
        refreshPending()
    }

    func addFiles(_ urls: [URL]) {
        var added = 0
        for url in urls {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let ext = url.pathExtension.isEmpty ? "jpg" : url.pathExtension
            let dest = coda.appendingPathComponent(newName(ext: ext))
            if (try? fm.copyItem(at: url, to: dest)) != nil { added += 1 }
        }
        importedNote = "\(added) file in coda"
        refreshPending()
    }

    nonisolated static func cameraName(for url: URL) -> String? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let tiff = p[kCGImagePropertyTIFFDictionary] as? [CFString: Any],
              let model = (tiff[kCGImagePropertyTIFFModel] as? String)?.trimmingCharacters(in: .whitespaces),
              !model.isEmpty else { return nil }
        let make = (tiff[kCGImagePropertyTIFFMake] as? String) ?? ""
        let brand = make.split(separator: " ").first.map { String($0).capitalized } ?? ""
        if brand.isEmpty || model.lowercased().contains(brand.lowercased()) || model.lowercased().hasPrefix("iphone") {
            return model
        }
        return "\(brand) \(model)"
    }

    func rememberedFamily(for camera: String) -> Family? {
        UserDefaults.standard.string(forKey: "fam.\(camera)").flatMap(Family.init(rawValue:))
    }

    // MARK: - Rullini

    func createRoll(size: Int, family: Family?, delay customDelay: TimeInterval? = nil) {
        let chosen = Array(pendingFiles.prefix(size))
        guard !chosen.isEmpty else { return }
        let id = (rolls.map(\.id).max() ?? 0) + 1
        var gen = SeededRandom(seed: UInt64(id) &* 7919 &+ UInt64(Date().timeIntervalSince1970))
        let fam = family ?? Family.allCases.randomElement(using: &gen) ?? .negativo
        let film = Films.random(in: fam, using: &gen)

        let folder = originali.appendingPathComponent(String(format: "Rullino %02d", id))
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        var names: [String] = []
        for (i, url) in chosen.enumerated() {
            let name = String(format: "%02d-", i + 1) + url.lastPathComponent
            if (try? fm.moveItem(at: url, to: folder.appendingPathComponent(name))) != nil {
                names.append(name)
            }
        }
        guard !names.isEmpty else { return }
        let camera = Self.cameraName(for: folder.appendingPathComponent(names[0])) ?? "Fotocamera"
        if let family { UserDefaults.standard.set(family.rawValue, forKey: "fam.\(camera)") }

        let fast = UserDefaults.standard.bool(forKey: "fast")
        let delay: TimeInterval = customDelay ?? (fast ? 60 : TimeInterval(Int.random(in: (4 * 3600)...(72 * 3600))))
        let roll = Roll(id: id, filmID: film.id, camera: camera, originals: names, prints: [],
                        createdAt: Date(), deliverAt: Date().addingTimeInterval(delay),
                        developed: false, opened: false,
                        jitter: [Double.random(in: -0.12...0.12),
                                 Double.random(in: -0.025...0.025),
                                 Double.random(in: -0.025...0.025)])
        rolls.append(roll)
        save()
        refreshPending()
        schedule(roll)
    }

    private func schedule(_ roll: Roll) {
        if SelfTest.active { return }
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Laboratorio"
        content.body = "C'è una busta pronta per te · \(roll.originals.count) pose"
        content.sound = .default
        let interval = max(5, roll.deliverAt.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: "roll-\(roll.id)", content: content, trigger: trigger)
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
            center.add(request)
        }
    }

    func markOpened(_ roll: Roll) {
        if let i = rolls.firstIndex(where: { $0.id == roll.id }) {
            rolls[i].opened = true
            save()
        }
    }

    // MARK: - Sviluppo

    func checkDeliveries() {
        guard !isDeveloping, let next = dueRolls.first else { return }
        isDeveloping = true
        Task {
            await develop(next)
            isDeveloping = false
            checkDeliveries()
        }
    }

    private func develop(_ roll: Roll) async {
        let film = Films.byID(roll.filmID)
        let inFolder = originali.appendingPathComponent(roll.folderName)
        let outFolder = sviluppate.appendingPathComponent(roll.folderName)
        try? fm.createDirectory(at: outFolder, withIntermediateDirectories: true)
        developing[roll.id] = 0
        var done: [String] = []
        let total = max(1, roll.originals.count)
        let jitter = roll.jitter
        for (i, name) in roll.originals.enumerated() {
            let input = inFolder.appendingPathComponent(name)
            let outName = String(format: "R%02d-%02d.jpg", roll.id, i + 1)
            let output = outFolder.appendingPathComponent(outName)
            let note = "Sviluppata con l'app Laboratorio · \(film.name) · rullino \(roll.number)"
            let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
                do {
                    try FilmEngine.develop(input: input, output: output, film: film, jitter: jitter, note: note)
                    return true
                } catch {
                    return false
                }
            }.value
            if ok { done.append(outName) }
            developing[roll.id] = Double(i + 1) / Double(total)
        }
        if let idx = rolls.firstIndex(where: { $0.id == roll.id }) {
            rolls[idx].prints = done
            rolls[idx].developed = true
            save()
        }
        developing[roll.id] = nil
    }
}
