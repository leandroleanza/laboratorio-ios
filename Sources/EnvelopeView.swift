import SwiftUI

struct EnvelopeView: View {
    @EnvironmentObject var store: LabStore
    @Environment(\.dismiss) private var dismiss
    let roll: Roll

    @State private var opened: Bool
    @State private var showPrints: Bool
    @State private var flap: Double
    @State private var index = 0
    @State private var drag: CGSize = .zero

    init(roll: Roll, alreadyOpen: Bool) {
        self.roll = roll
        _opened = State(initialValue: alreadyOpen)
        _showPrints = State(initialValue: alreadyOpen)
        _flap = State(initialValue: alreadyOpen ? 178 : 0)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.background.ignoresSafeArea()
                if showPrints {
                    printsView(geo)
                } else {
                    envelopeView(geo)
                }
                VStack {
                    HStack {
                        Spacer()
                        Button("Chiudi") { dismiss() }
                            .font(.subheadline)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Theme.panel, in: Capsule())
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.horizontal, 16)
                    Spacer()
                }
            }
        }
    }

    // MARK: Busta

    private func envelopeView(_ geo: GeometryProxy) -> some View {
        let w = min(geo.size.width * 0.84, 360)
        let h = w * 0.68
        return VStack(spacing: 28) {
            EnvelopeArt(roll: roll, flap: flap)
                .frame(width: w, height: h)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            guard !opened else { return }
                            flap = max(0, min(178, Double(-v.translation.height) * 1.5))
                        }
                        .onEnded { v in
                            guard !opened else { return }
                            if flap > 55 || abs(v.translation.height) < 6 {
                                open()
                            } else {
                                withAnimation(.easeOut(duration: 0.3)) { flap = 0 }
                            }
                        }
                )
            Text("Tira su il lembo, o tocca la busta")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .opacity(opened ? 0 : 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 60)
    }

    private func open() {
        guard !opened else { return }
        opened = true
        store.markOpened(roll)
        withAnimation(.easeInOut(duration: 0.7)) { flap = 178 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation(.easeInOut(duration: 0.5)) { showPrints = true }
        }
    }

    // MARK: Stampe

    private func tilt(_ i: Int) -> Double { (Double((i * 37) % 9) - 4) * 0.6 }

    private func visible(_ n: Int) -> [Int] {
        (0..<min(3, n)).reversed().map { (index + $0) % n }
    }

    private func printsView(_ geo: GeometryProxy) -> some View {
        let n = roll.prints.count
        let maxW = geo.size.width * 0.9
        let maxH = geo.size.height * 0.62
        return VStack(spacing: 18) {
            Spacer(minLength: 56)
            if n == 0 {
                Text("Il laboratorio non è riuscito a sviluppare queste foto.")
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .padding()
            } else {
                ZStack {
                    ForEach(visible(n), id: \.self) { i in
                        let isTop = i == index
                        PrintCard(url: store.printURL(roll, i))
                            .frame(maxWidth: maxW, maxHeight: maxH)
                            .rotationEffect(.degrees(isTop ? Double(drag.width) * 0.05 + tilt(i) : tilt(i)))
                            .offset(isTop ? drag : CGSize(width: tilt(i) * 2, height: 0))
                            .zIndex(isTop ? 3 : (i == (index + 1) % n ? 2 : 1))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: maxH + 24)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in drag = v.translation }
                        .onEnded { v in
                            if abs(v.translation.width) > 80 {
                                advance(v.translation.width > 0 ? 1 : -1, n)
                            } else if abs(v.translation.width) < 6 && abs(v.translation.height) < 6 {
                                advance(1, n)
                            } else {
                                withAnimation(.easeOut(duration: 0.3)) { drag = .zero }
                            }
                        }
                )
            }
            Spacer(minLength: 0)
            footer(n)
        }
        .padding(.bottom, 16)
        .transition(.opacity)
    }

    private func advance(_ dir: Int, _ n: Int) {
        guard n > 0 else { return }
        withAnimation(.easeOut(duration: 0.22)) {
            drag = CGSize(width: CGFloat(dir) * 500, height: -30)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            let t = Transaction(animation: nil)
            withTransaction(t) {
                index = (index + 1) % n
                drag = .zero
            }
        }
    }

    private func footer(_ n: Int) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 18) {
                Button {
                    guard n > 0 else { return }
                    withAnimation(.easeOut(duration: 0.25)) { index = (index - 1 + n) % n }
                } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                Text("Fotogramma \(min(index + 1, max(n, 1))) di \(n)")
                    .font(.footnote).foregroundStyle(Theme.muted)
                    .frame(minWidth: 170)
                Button {
                    advance(1, n)
                } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
            }
            .foregroundStyle(Theme.ink)
            if n > 0 {
                ShareLink(items: (0..<n).map { store.printURL(roll, $0) }) {
                    Label("Esporta le stampe", systemImage: "square.and.arrow.up")
                        .font(.subheadline)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Theme.panel, in: Capsule())
                        .foregroundStyle(Theme.ink)
                }
            }
        }
    }
}
