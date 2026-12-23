import SwiftUI
import UIKit
import ImageIO
import UniformTypeIdentifiers

/// Prova automatica usata solo dalla compilazione di controllo (argomento -selftest).
enum SelfTest {
    static var active: Bool { CommandLine.arguments.contains("-selftest") }

    static var openRoll: Int? {
        guard let i = CommandLine.arguments.firstIndex(of: "-selftest-roll"),
              i + 1 < CommandLine.arguments.count else { return nil }
        return Int(CommandLine.arguments[i + 1])
    }

    static func makeImage(variant: Int, to url: URL) {
        let size = variant == 0 ? CGSize(width: 3000, height: 2000) : CGSize(width: 2000, height: 3000)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { ctx in
            let c = ctx.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let colors: [CGColor] = variant == 0
                ? [UIColor(red: 0.98, green: 0.62, blue: 0.30, alpha: 1).cgColor,
                   UIColor(red: 0.85, green: 0.45, blue: 0.40, alpha: 1).cgColor,
                   UIColor(red: 0.22, green: 0.30, blue: 0.52, alpha: 1).cgColor]
                : [UIColor(red: 0.80, green: 0.72, blue: 0.62, alpha: 1).cgColor,
                   UIColor(red: 0.55, green: 0.45, blue: 0.38, alpha: 1).cgColor,
                   UIColor(red: 0.20, green: 0.16, blue: 0.14, alpha: 1).cgColor]
            let grad = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 0.5, 1])!
            c.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            if variant == 0 {
                // sole con alone, colline scure, mare
                c.setFillColor(UIColor.white.cgColor)
                c.fillEllipse(in: CGRect(x: 1900, y: 700, width: 220, height: 220))
                c.setFillColor(UIColor(red: 0.10, green: 0.12, blue: 0.16, alpha: 1).cgColor)
                c.move(to: CGPoint(x: 0, y: 1250)); c.addLine(to: CGPoint(x: 700, y: 1000))
                c.addLine(to: CGPoint(x: 1500, y: 1200)); c.addLine(to: CGPoint(x: 2300, y: 950))
                c.addLine(to: CGPoint(x: 3000, y: 1150)); c.addLine(to: CGPoint(x: 3000, y: 2000))
                c.addLine(to: CGPoint(x: 0, y: 2000)); c.fillPath()
                c.setFillColor(UIColor(red: 0.95, green: 0.80, blue: 0.55, alpha: 0.85).cgColor)
                c.fill(CGRect(x: 1750, y: 1500, width: 520, height: 14))
            } else {
                // finestra molto luminosa, volto, abito
                c.setFillColor(UIColor(white: 1, alpha: 1).cgColor)
                c.fill(CGRect(x: 1250, y: 250, width: 500, height: 800))
                c.setFillColor(UIColor(red: 0.86, green: 0.66, blue: 0.54, alpha: 1).cgColor)
                c.fillEllipse(in: CGRect(x: 650, y: 900, width: 520, height: 660))
                c.setFillColor(UIColor(red: 0.12, green: 0.08, blue: 0.06, alpha: 1).cgColor)
                c.fillEllipse(in: CGRect(x: 620, y: 820, width: 580, height: 380))
                c.setFillColor(UIColor(red: 0.18, green: 0.32, blue: 0.55, alpha: 1).cgColor)
                c.fill(CGRect(x: 380, y: 1700, width: 1000, height: 1300))
            }
        }
        guard let cg = image.cgImage,
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
        let tiff: [CFString: Any] = [kCGImagePropertyTIFFMake: "NIKON CORPORATION",
                                     kCGImagePropertyTIFFModel: "NIKON Df"]
        let exif: [CFString: Any] = [kCGImagePropertyExifExposureTime: 0.004,
                                     kCGImagePropertyExifFNumber: 5.6,
                                     kCGImagePropertyExifISOSpeedRatings: [200],
                                     kCGImagePropertyExifFocalLength: 35,
                                     kCGImagePropertyExifLensModel: "35mm f/2D",
                                     kCGImagePropertyExifDateTimeOriginal: "2026:12:01 17:42:10"]
        let props: [CFString: Any] = [kCGImagePropertyTIFFDictionary: tiff,
                                      kCGImagePropertyExifDictionary: exif,
                                      kCGImageDestinationLossyCompressionQuality: 0.95]
        CGImageDestinationAddImage(dest, cg, props as CFDictionary)
        CGImageDestinationFinalize(dest)
    }
}

extension LabStore {
    func runSelfTest() {
        guard rolls.isEmpty else { return }
        let families: [Family] = [.negativo, .diapositiva, .bn]
        for (k, fam) in families.enumerated() {
            for j in 0..<2 {
                let url = coda.appendingPathComponent(String(format: "%03d-%d-test.jpg", k, j))
                SelfTest.makeImage(variant: j, to: url)
            }
            refreshPending()
            createRoll(size: 2, family: fam, delay: 0)
        }
        checkDeliveries()
    }
}
