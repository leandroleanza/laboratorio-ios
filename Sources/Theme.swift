import SwiftUI
import ImageIO

enum Theme {
    static let background = Color(red: 0.11, green: 0.10, blue: 0.09)
    static let panel = Color(red: 0.17, green: 0.15, blue: 0.13)
    static let ink = Color(red: 0.95, green: 0.92, blue: 0.87)
    static let muted = Color(red: 0.66, green: 0.62, blue: 0.55)
    static let kraft = Color(red: 0.78, green: 0.65, blue: 0.44)
    static let kraftDark = Color(red: 0.71, green: 0.56, blue: 0.35)
    static let kraftInside = Color(red: 0.85, green: 0.74, blue: 0.56)
    static let accent = Color(red: 0.89, green: 0.42, blue: 0.18)
    static let paper = Color(red: 0.97, green: 0.95, blue: 0.92)
    static let label = Color(red: 0.94, green: 0.90, blue: 0.83)
    static func hand(_ size: CGFloat) -> Font { .custom("BradleyHand-Bold", size: size) }
    static func mono(_ size: CGFloat) -> Font { .system(size: size, design: .monospaced) }
}

enum ThumbCache {
    static let cache = NSCache<NSURL, UIImage>()

    static func load(_ url: URL, maxPixel: CGFloat) async -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel,
                kCGImageSourceShouldCacheImmediately: true,
            ]
            guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else { return nil }
            return UIImage(cgImage: cg)
        }.value
        if let image { cache.setObject(image, forKey: url as NSURL) }
        return image
    }
}

struct PrintCard: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Rectangle().fill(Color(white: 0.85)).aspectRatio(1.5, contentMode: .fit)
            }
        }
        .padding(10)
        .background(Theme.paper)
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
        .task(id: url) { image = await ThumbCache.load(url, maxPixel: 1800) }
    }
}

struct EnvelopeFront: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct FlapShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// La busta chiusa, con l'etichetta scritta a mano.
struct EnvelopeArt: View {
    let roll: Roll
    var flap: Double = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 4).fill(Theme.kraftDark)
                EnvelopeFront().fill(Theme.kraft)
                    .overlay(alignment: .bottom) {
                        label.frame(width: w * 0.86, height: h * 0.40).padding(.bottom, h * 0.07)
                    }
                FlapShape()
                    .fill(flap > 90 ? Theme.kraftInside : Theme.kraft)
                    .frame(width: w, height: h * 0.58)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 2)
                    .scaleEffect(x: 1, y: CGFloat(cos(flap * .pi / 180)), anchor: .top)
                Circle().fill(Theme.accent)
                    .frame(width: 28, height: 28)
                    .offset(y: h * 0.58 - 14)
                    .opacity(flap > 8 ? 0 : 1)
            }
            .frame(width: w, height: h)
            .shadow(color: .black.opacity(0.5), radius: 18, y: 12)
        }
    }

    private var label: some View {
        let film = Films.byID(roll.filmID)
        return ZStack {
            RoundedRectangle(cornerRadius: 2).fill(Theme.label)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 2) {
                GridRow {
                    field("RULLINO N.", roll.number)
                    field("POSE", "\(roll.originals.count)")
                }
                GridRow {
                    field("PELLICOLA", film.name)
                    field("FOTOCAMERA", roll.camera)
                }
            }
            .padding(8)
        }
    }

    private func field(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(Theme.mono(8)).foregroundStyle(Color(red: 0.48, green: 0.42, blue: 0.35))
            Text(value).font(Theme.hand(17)).foregroundStyle(Color(red: 0.12, green: 0.24, blue: 0.48))
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}
