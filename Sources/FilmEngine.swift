import Foundation
import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import UniformTypeIdentifiers

enum FilmEngineError: Error { case unreadable, renderFailed, writeFailed }

enum FilmEngine {
    static let context = CIContext(options: [.cacheIntermediates: false])

    /// Sviluppa una foto: look pellicola, e copia dei metadati originali (EXIF, TIFF, GPS) con una nota.
    static func develop(input: URL, output: URL, film: Film, jitter: [Double], note: String) throws {
        try autoreleasepool {
            guard let source = CIImage(contentsOf: input, options: [.applyOrientationProperty: true]) else {
                throw FilmEngineError.unreadable
            }
            let extent = source.extent
            let longEdge = Double(max(extent.width, extent.height))
            var img = source

            // Esposizione (in luce lineare) con piccola variazione per rullino
            let exposure = CIFilter.exposureAdjust()
            exposure.inputImage = img
            exposure.ev = Float(jitter.count > 0 ? jitter[0] : 0)
            img = exposure.outputImage ?? img

            // Da qui si lavora in sRGB "a gamma", come in camera oscura
            let toGamma = CIFilter.linearToSRGBToneCurve()
            toGamma.inputImage = img
            img = toGamma.outputImage ?? img

            if let m = film.mono {
                let f = CIFilter.colorMatrix()
                f.inputImage = img
                let v = CIVector(x: CGFloat(m[0]), y: CGFloat(m[1]), z: CGFloat(m[2]), w: 0)
                f.rVector = v
                f.gVector = v
                f.bVector = v
                f.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
                f.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
                img = f.outputImage ?? img
            }

            // Curva tonale
            let curve = CIFilter.toneCurve()
            curve.inputImage = img
            curve.point0 = CGPoint(x: film.curve[0], y: film.curve[1])
            curve.point1 = CGPoint(x: film.curve[2], y: film.curve[3])
            curve.point2 = CGPoint(x: film.curve[4], y: film.curve[5])
            curve.point3 = CGPoint(x: film.curve[6], y: film.curve[7])
            curve.point4 = CGPoint(x: film.curve[8], y: film.curve[9])
            img = curve.outputImage ?? img

            // Dominante di colore (guadagno e fondo)
            let gr = film.gain[0] * (1 + (jitter.count > 1 ? jitter[1] : 0))
            let gb = film.gain[2] * (1 + (jitter.count > 2 ? jitter[2] : 0))
            let cast = CIFilter.colorMatrix()
            cast.inputImage = img
            cast.rVector = CIVector(x: CGFloat(gr), y: 0, z: 0, w: 0)
            cast.gVector = CIVector(x: 0, y: CGFloat(film.gain[1]), z: 0, w: 0)
            cast.bVector = CIVector(x: 0, y: 0, z: CGFloat(gb), w: 0)
            cast.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
            cast.biasVector = CIVector(x: CGFloat(film.lift[0]), y: CGFloat(film.lift[1]), z: CGFloat(film.lift[2]), w: 0)
            img = cast.outputImage ?? img

            let controls = CIFilter.colorControls()
            controls.inputImage = img
            controls.saturation = Float(film.saturation)
            controls.contrast = Float(film.contrast)
            controls.brightness = 0
            img = controls.outputImage ?? img

            // Alone rosso attorno alle alte luci
            if film.halation > 0.01 {
                let isolate = CIFilter.toneCurve()
                isolate.inputImage = img
                isolate.point0 = CGPoint(x: 0, y: 0)
                isolate.point1 = CGPoint(x: 0.6, y: 0)
                isolate.point2 = CGPoint(x: 0.78, y: 0.12)
                isolate.point3 = CGPoint(x: 0.9, y: 0.55)
                isolate.point4 = CGPoint(x: 1, y: 1)
                var glow = isolate.outputImage ?? img

                let h = CGFloat(film.halation)
                let tint = CIFilter.colorMatrix()
                tint.inputImage = glow
                tint.rVector = CIVector(x: h, y: 0, z: 0, w: 0)
                tint.gVector = CIVector(x: 0, y: h * 0.3, z: 0, w: 0)
                tint.bVector = CIVector(x: 0, y: 0, z: h * 0.1, w: 0)
                tint.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
                tint.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
                glow = tint.outputImage ?? glow

                let blur = CIFilter.gaussianBlur()
                blur.inputImage = glow.clampedToExtent()
                blur.radius = Float(longEdge * 0.007)
                glow = (blur.outputImage ?? glow).cropped(to: extent)

                let screen = CIFilter.screenBlendMode()
                screen.inputImage = glow
                screen.backgroundImage = img
                img = (screen.outputImage ?? img).cropped(to: extent)
            }

            // Grana
            if film.grain > 0.01, let noise0 = CIFilter.randomGenerator().outputImage {
                let s = CGFloat(max(0.6, film.grainSize * longEdge / 3000.0))
                let shifted = noise0.transformed(by: CGAffineTransform(
                    translationX: CGFloat.random(in: 0...5000), y: CGFloat.random(in: 0...5000)))
                var n = shifted.transformed(by: CGAffineTransform(scaleX: s, y: s))
                let a = CGFloat(film.grain)
                let mix = CIFilter.colorMatrix()
                mix.inputImage = n
                let v = CIVector(x: 0.299 * a, y: 0.587 * a, z: 0.114 * a, w: 0)
                mix.rVector = v
                mix.gVector = v
                mix.bVector = v
                mix.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
                let b = 0.5 * (1 - a)
                mix.biasVector = CIVector(x: b, y: b, z: b, w: 1)
                n = (mix.outputImage ?? n).cropped(to: extent)

                let overlay = CIFilter.overlayBlendMode()
                overlay.inputImage = n
                overlay.backgroundImage = img
                img = (overlay.outputImage ?? img).cropped(to: extent)
            }

            // Vignettatura
            if film.vignette > 0.01 {
                let vg = CIFilter.vignette()
                vg.inputImage = img
                vg.intensity = Float(film.vignette)
                vg.radius = 1.5
                img = (vg.outputImage ?? img).cropped(to: extent)
            }

            let toLinear = CIFilter.sRGBToneCurveToLinear()
            toLinear.inputImage = img
            img = toLinear.outputImage ?? img

            guard let cg = context.createCGImage(img, from: extent, format: .RGBA8,
                                                 colorSpace: CGColorSpace(name: CGColorSpace.sRGB)) else {
                throw FilmEngineError.renderFailed
            }

            // Metadati: si copiano quelli della fotocamera originale
            var props: [CFString: Any] = [:]
            if let src = CGImageSourceCreateWithURL(input as CFURL, nil),
               let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
                for key in [kCGImagePropertyExifDictionary, kCGImagePropertyTIFFDictionary,
                            kCGImagePropertyGPSDictionary, kCGImagePropertyIPTCDictionary] {
                    if let value = p[key] { props[key] = value }
                }
            }
            var tiff = (props[kCGImagePropertyTIFFDictionary] as? [CFString: Any]) ?? [:]
            tiff[kCGImagePropertyTIFFOrientation] = 1
            tiff[kCGImagePropertyTIFFSoftware] = "Laboratorio"
            tiff[kCGImagePropertyTIFFImageDescription] = note
            props[kCGImagePropertyTIFFDictionary] = tiff
            var exif = (props[kCGImagePropertyExifDictionary] as? [CFString: Any]) ?? [:]
            exif[kCGImagePropertyExifPixelXDimension] = nil
            exif[kCGImagePropertyExifPixelYDimension] = nil
            exif[kCGImagePropertyExifUserComment] = note
            props[kCGImagePropertyExifDictionary] = exif
            props[kCGImagePropertyOrientation] = 1
            props[kCGImageDestinationLossyCompressionQuality] = 0.92

            guard let dest = CGImageDestinationCreateWithURL(output as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
                throw FilmEngineError.writeFailed
            }
            CGImageDestinationAddImage(dest, cg, props as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { throw FilmEngineError.writeFailed }
        }
    }
}
