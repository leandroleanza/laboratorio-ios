import Foundation
import CoreGraphics

enum Family: String, Codable, CaseIterable, Identifiable, Sendable {
    case negativo, diapositiva, bn
    var id: String { rawValue }
    var title: String {
        switch self {
        case .negativo: return "Negativo colore"
        case .diapositiva: return "Diapositiva"
        case .bn: return "Bianco e nero"
        }
    }
}

struct Film: Sendable, Identifiable {
    let id: String
    let name: String
    let family: Family
    let iso: Int
    let curve: [Double]      // 5 punti x,y
    let gain: [Double]       // r,g,b moltiplicativo
    let lift: [Double]       // r,g,b additivo
    let saturation: Double
    let contrast: Double
    let grain: Double
    let grainSize: Double
    let halation: Double
    let vignette: Double
    let mono: [Double]?      // pesi r,g,b per il bianco e nero

    var kind: String { "\(family.title.lowercased()) \(iso)" }
}

struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

enum Films {
    static let all: [Film] = [
        Film(id: "aurora400", name: "Aurora 400", family: .negativo, iso: 400,
             curve: [0, 0.045, 0.25, 0.27, 0.5, 0.52, 0.75, 0.77, 1, 0.97],
             gain: [1.04, 1.0, 0.94], lift: [0.012, 0.006, 0.0],
             saturation: 0.96, contrast: 0.96, grain: 0.22, grainSize: 1.1,
             halation: 0.25, vignette: 0.25, mono: nil),
        Film(id: "ambra200", name: "Ambra 200", family: .negativo, iso: 200,
             curve: [0, 0.04, 0.25, 0.26, 0.5, 0.53, 0.75, 0.78, 1, 0.97],
             gain: [1.07, 1.01, 0.90], lift: [0.014, 0.007, 0.0],
             saturation: 1.05, contrast: 0.98, grain: 0.16, grainSize: 1.0,
             halation: 0.20, vignette: 0.22, mono: nil),
        Film(id: "salmastro800", name: "Salmastro 800", family: .negativo, iso: 800,
             curve: [0, 0.055, 0.25, 0.27, 0.5, 0.5, 0.75, 0.75, 1, 0.96],
             gain: [0.97, 1.01, 1.03], lift: [0.0, 0.008, 0.012],
             saturation: 0.92, contrast: 1.04, grain: 0.34, grainSize: 1.3,
             halation: 0.30, vignette: 0.30, mono: nil),
        Film(id: "lucida100", name: "Lucida 100", family: .diapositiva, iso: 100,
             curve: [0, 0, 0.25, 0.20, 0.5, 0.5, 0.75, 0.82, 1, 1],
             gain: [1.02, 1.0, 0.98], lift: [0, 0, 0],
             saturation: 1.25, contrast: 1.12, grain: 0.08, grainSize: 0.9,
             halation: 0.05, vignette: 0.18, mono: nil),
        Film(id: "vetro50", name: "Vetro 50", family: .diapositiva, iso: 50,
             curve: [0, 0, 0.25, 0.21, 0.5, 0.5, 0.75, 0.81, 1, 1],
             gain: [0.98, 1.0, 1.04], lift: [0, 0, 0.004],
             saturation: 1.15, contrast: 1.10, grain: 0.05, grainSize: 0.8,
             halation: 0.04, vignette: 0.15, mono: nil),
        Film(id: "crepuscolo200", name: "Crepuscolo 200", family: .diapositiva, iso: 200,
             curve: [0, 0, 0.25, 0.19, 0.5, 0.49, 0.75, 0.83, 1, 1],
             gain: [1.06, 1.0, 0.93], lift: [0, 0, 0],
             saturation: 1.30, contrast: 1.15, grain: 0.12, grainSize: 1.0,
             halation: 0.08, vignette: 0.22, mono: nil),
        Film(id: "monolith400", name: "Monolith 400", family: .bn, iso: 400,
             curve: [0, 0.02, 0.25, 0.21, 0.5, 0.5, 0.75, 0.80, 1, 0.98],
             gain: [1.0, 1.0, 1.0], lift: [0.008, 0.004, 0.0],
             saturation: 1.0, contrast: 1.12, grain: 0.38, grainSize: 1.2,
             halation: 0.08, vignette: 0.30, mono: [0.30, 0.55, 0.15]),
        Film(id: "argento100", name: "Argento 100", family: .bn, iso: 100,
             curve: [0, 0.02, 0.25, 0.23, 0.5, 0.5, 0.75, 0.77, 1, 0.98],
             gain: [1.0, 1.0, 1.0], lift: [0.006, 0.003, 0.0],
             saturation: 1.0, contrast: 1.0, grain: 0.16, grainSize: 0.9,
             halation: 0.05, vignette: 0.20, mono: [0.33, 0.50, 0.17]),
        Film(id: "carbone1600", name: "Carbone 1600", family: .bn, iso: 1600,
             curve: [0, 0, 0.25, 0.17, 0.5, 0.5, 0.75, 0.83, 1, 1],
             gain: [1.0, 1.0, 1.0], lift: [0.0, 0.0, 0.0],
             saturation: 1.0, contrast: 1.25, grain: 0.62, grainSize: 1.6,
             halation: 0.15, vignette: 0.40, mono: [0.40, 0.45, 0.15]),
    ]

    static func byID(_ id: String) -> Film { all.first { $0.id == id } ?? all[0] }

    static func random(in family: Family, using g: inout SeededRandom) -> Film {
        let pool = all.filter { $0.family == family }
        return pool.randomElement(using: &g) ?? all[0]
    }
}

struct Roll: Codable, Identifiable, Equatable {
    var id: Int
    var filmID: String
    var camera: String
    var originals: [String]
    var prints: [String]
    var createdAt: Date
    var deliverAt: Date
    var developed: Bool
    var opened: Bool
    var jitter: [Double]

    var number: String { String(format: "%02d", id) }
    var folderName: String { "Rullino \(number)" }
}
