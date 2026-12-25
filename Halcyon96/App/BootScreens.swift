import SwiftUI

/// Power-on self test: a BIOS screen that counts the memory.
struct PostScreen: View {
    let insets: EdgeInsets
    let done: () -> Void
    @State private var lines: [String] = []
    @State private var memory = 0
    @State private var finished = false

    /// BIOS text stays in English, like the real thing.
    private static var script: [(Double, String)] {
        let d = Daily.shared
        var s: [(Double, String)] = [
            (0.0, "Halcyon Systems BIOS v1.06"),
            (0.0, "Copyright (C) 1994-96 Halcyon Systems"),
            (0.15, ""),
            (0.1, "Kingfisher 486DX2-66 CPU"),
            (0.1, "MEMTEST"),
            (1.0, ""),
            (0.1, "Detecting drives..."),
            (0.35, "Drive C:|HALCYON HD-1207, 1207 MB"),
            (0.25, "Drive D:|CD-ROM 4X"),
            (0.2, "Pointer:|Finger, 1 button"),
            (0.3, "Uptime:|\(d.uptime) \(d.uptime == 1 ? "day" : "days") in a row"),
        ]
        if d.batterySaved { s.append((0.3, "UPS:|Backup battery saved your Uptime")) }
        s += [(0.35, ""), (0.1, "Starting \(Edition.current.fullName)..."), (0.6, "END")]
        return s
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Sprite(rows: PixelArt.kingfisher, pixel: 2.5)
                    Spacer()
                }
                .padding(.bottom, 10)
                ForEach(lines.indices, id: \.self) { i in
                    let parts = lines[i].split(separator: "|").map(String.init)
                    HStack(spacing: 0) {
                        if parts.count == 2 {
                            Text(parts[0]).frame(width: 84, alignment: .leading).padding(.leading, 12)
                            Text(parts[1])
                        } else {
                            Text(lines[i] == "MEMTEST" ? "Memory Test:  \(memory)K\(memory >= 16384 ? " OK" : "")" : lines[i])
                        }
                    }
                    .font(.halcyon())
                    .foregroundStyle(Color(hex: 0xC6C6BE))
                }
            }
            .padding(.top, insets.top + 16)
            .padding(.horizontal, 18)

            VStack {
                Spacer()
                Text(T("Tap to skip")).font(.halcyon()).foregroundStyle(Color(hex: 0x6E706C))
                    .padding(.bottom, insets.bottom + 20)
            }
            .frame(maxWidth: .infinity)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .task {
            Sound.shared.play(.post)
            for (delay, line) in Self.script {
                try? await Task.sleep(for: .seconds(delay))
                if finished { return }
                if line == "END" { break }
                lines.append(line)
                if line == "MEMTEST" {
                    while memory < 16384 {
                        try? await Task.sleep(for: .milliseconds(28))
                        if finished { return }
                        memory = min(16384, memory + 512)
                    }
                }
            }
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        done()
    }
}

/// The Halcyon 96 logo screen, where the startup chime plays.
struct SplashScreen: View {
    let done: () -> Void
    @State private var progress = 0
    @State private var finished = false
    @State private var appear = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Edition.current.deep, UI.teal, UI.tealLight], startPoint: .top, endPoint: .bottom)
            Dither(color: .black.opacity(0.12))
            VStack(spacing: 18) {
                Spacer()
                Sprite(rows: PixelArt.kingfisher, pixel: 7)
                    .scaleEffect(appear ? 1 : 0.85)
                    .opacity(appear ? 1 : 0)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(T("Halcyon")).font(.halcyon(3.5, bold: true)).foregroundStyle(.white)
                    Text(Edition.current.number).font(.halcyon(3.5, bold: true)).foregroundStyle(UI.orange)
                }
                .shadow(color: .black.opacity(0.5), radius: 0, x: UI.px * 2, y: UI.px * 2)
                Text(Edition.current.tagline).font(.halcyon(1.2)).foregroundStyle(Color(hex: 0xE6E6DE))
                Spacer()
                HStack(spacing: UI.px * 2) {
                    ForEach(0..<16, id: \.self) { i in
                        (i < progress ? UI.orange : Color.clear).frame(width: 10, height: 14)
                    }
                }
                .padding(UI.px * 3)
                .bevel(.sunken, fill: Edition.current.deep)
                Text(T("\u{00a9} {0} Halcyon Systems", ["1996", "1997", "1998", "1999"][Edition.current.rawValue])).font(.halcyon()).foregroundStyle(Color(hex: 0xC6C6BE))
                    .padding(.bottom, 50)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .task {
            playStartupSound()
            withAnimation(.easeOut(duration: 0.9)) { appear = true }
            for _ in 0..<16 {
                try? await Task.sleep(for: .milliseconds(Int.random(in: 120...300)))
                if finished { return }
                progress += 1
            }
            try? await Task.sleep(for: .milliseconds(350))
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        done()
    }

    /// The classic chime, or the Tune Box song chosen in File > Set as Startup Sound.
    private func playStartupSound() {
        let p = Prefs.shared
        if let id = UUID(uuidString: p.startupTune), let f = Disk.shared.file(id), !f.trashed, f.kind == .tune {
            let tune = Tune(bytes: f.pixels)
            if !tune.isEmpty { Sound.shared.playSamples { Sound.shared.renderTune(tune, times: 2, loop: false) }; return }
        }
        Sound.shared.play(.chime)
    }
}

struct ShuttingDownScreen: View {
    let done: () -> Void

    var body: some View {
        ZStack {
            UI.desktop
            VStack(spacing: 14) {
                Sprite(rows: PixelArt.kingfisher, pixel: 4)
                Text(T("Please wait while Halcyon\nsaves your settings\u{2026}"))
                    .font(.halcyon(1.2)).foregroundStyle(UI.ink).multilineTextAlignment(.center)
            }
            .padding(24)
            .bevel(.raised)
        }
        .task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(.easeIn(duration: 0.3)) { done() }
        }
    }
}

struct SafeToTurnOffScreen: View {
    let restart: () -> Void

    var body: some View {
        ZStack {
            Color.black
            VStack(spacing: 24) {
                Text(T("It's now safe to turn off\nyour iPhone."))
                    .font(.halcyon(1.6, bold: true))
                    .foregroundStyle(UI.orange)
                    .multilineTextAlignment(.center)
                Text(T("Tap anywhere to start Halcyon again."))
                    .font(.halcyon())
                    .foregroundStyle(Color(hex: 0x6E706C))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { restart() }
    }
}
