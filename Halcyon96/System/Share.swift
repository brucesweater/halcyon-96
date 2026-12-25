import SwiftUI
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

/// Sending things out of Halcyon: pictures as framed PNGs, the pet's ID card, tunes as
/// audio and Quest Maker levels as .h96 files that open in Halcyon on a friend's iPhone.
enum Share {
    /// Shows the iOS share sheet over everything. `done` hears whether something was sent:
    /// copying it, printing it or saving it on this iPhone doesn't count.
    static func present(_ items: [Any], done: ((Bool) -> Void)? = nil) {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let root = scene.keyWindow?.rootViewController ?? scene.windows.first?.rootViewController else { return }
        var top = root
        while let p = top.presentedViewController { top = p }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { type, completed, _, _ in
            let keptHere: [UIActivity.ActivityType] = [.copyToPasteboard, .print, .saveToCameraRoll, .addToReadingList,
                                                       .init("com.apple.DocumentManagerUICore.SaveToFiles")]
            done?(completed && !keptHere.contains { $0 == type })
        }
        if let pop = vc.popoverPresentationController {
            pop.sourceView = top.view
            pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
            pop.permittedArrowDirections = []
        }
        top.present(vc, animated: true)
    }

    static var caption: String { T("Made with Halcyon 96, a made-up 1990s computer for iPhone.") }

    /// A fresh, empty folder for one share, so the file keeps its own name.
    private static func folder() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("share-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func base(_ name: String) -> String {
        safe(String(name.prefix { $0 != "." }))
    }

    /// A pet's name can hold anything; keep characters a file name can't have out of it.
    private static func safe(_ name: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.controlCharacters)
        let cleaned = String(String.UnicodeScalarView(name.unicodeScalars.map { bad.contains($0) ? "-" : $0 }))
            .trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "HALCYON" : String(cleaned.prefix(40))
    }

    @MainActor
    static func png<V: View>(_ view: V, named name: String) -> URL? {
        let r = ImageRenderer(content: view.environment(\.colorScheme, .light))
        r.scale = 3
        guard let data = r.uiImage?.pngData() else { return nil }
        let url = folder().appendingPathComponent(safe(name) + ".png")
        do { try data.write(to: url) } catch { return nil }
        return url
    }

    // MARK: things to share

    @MainActor
    static func picture(_ f: DiskFile) {
        guard let url = png(SharedPicture(name: f.name, pixels: f.pixels), named: base(f.name)) else { return }
        present([url, caption])
    }

    @MainActor
    static func petCard(_ pet: Pet) {
        guard let url = png(PetCard(pet: pet), named: base(pet.design.name.uppercased()) + "-ID") else { return }
        present([url, caption])
    }

    @MainActor
    static func certificate(_ a: Award) {
        let card = CertificateCard(award: a, date: Awards.date(a.id) ?? Date()).padding(16).background(UI.desktop)
        guard let url = png(card, named: "CERT-" + base(a.title.en.uppercased())) else { return }
        present([url, caption])
    }

    /// A Paint flipbook as an animated GIF that plays right in Messages.
    static func gif(_ f: DiskFile) {
        let frames = f.allFrames, name = base(f.name), delay = 1 / Double(max(1, f.fps ?? 4))
        DispatchQueue.global(qos: .userInitiated).async {
            let url = folder().appendingPathComponent(safe(name) + ".gif")
            guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else { return }
            CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            for fr in frames {
                guard let img = image(fr, scale: 8) else { continue }
                CGImageDestinationAddImage(dest, img, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
            }
            guard CGImageDestinationFinalize(dest) else { return }
            DispatchQueue.main.async { present([url, caption]) }
        }
    }

    /// A 48×48 picture as a crisp bitmap, `scale` pixels per picture pixel.
    static func image(_ pixels: [UInt8], scale: Int) -> CGImage? {
        let n = PicPalette.size, w = n * scale
        guard pixels.count == n * n else { return nil }
        var data = [UInt8](repeating: 255, count: w * w * 4)
        for y in 0..<w {
            for x in 0..<w {
                let c = PicPalette.hex[Int(pixels[(y / scale) * n + x / scale]) % PicPalette.count]
                let i = (y * w + x) * 4
                data[i] = UInt8(c >> 16 & 0xFF); data[i + 1] = UInt8(c >> 8 & 0xFF); data[i + 2] = UInt8(c & 0xFF)
            }
        }
        guard let provider = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(width: w, height: w, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)
    }

    static func tune(_ f: DiskFile) {
        let tune = Tune(bytes: f.pixels)
        let name = base(f.name)
        DispatchQueue.global(qos: .userInitiated).async {
            let samples = Sound.shared.renderTune(tune, times: 4, loop: false)
            let url = audioFile(samples, named: name)
            DispatchQueue.main.async { if let url { present([url, caption]) } }
        }
    }

    /// Any disk file as a .h96 document that Halcyon can open (Quest Maker levels, mostly).
    static func file(_ f: DiskFile) {
        guard let data = try? JSONEncoder().encode(SharedFile(f)) else { return }
        let url = folder().appendingPathComponent(base(f.name) + "." + SharedFile.ext)
        guard (try? data.write(to: url)) != nil else { return }
        present([url, f.kind == .level ? T("A Quest Maker level for Halcyon 96. Open it in Halcyon to play.") : caption])
    }

    static func text(_ f: DiskFile) {
        let url = folder().appendingPathComponent(base(f.name) + ".txt")
        guard (try? f.text.write(to: url, atomically: true, encoding: .utf8)) != nil else { return }
        present([url])
    }

    /// The right kind of share for each file on the disk.
    @MainActor
    static func any(_ f: DiskFile) {
        switch f.kind {
        case .picture: if f.frames == nil { picture(f) } else { gif(f) }
        case .tune: tune(f)
        case .level: file(f)
        case .text: text(f)
        }
    }

    /// AAC in an .m4a, so it plays right inside Messages; WAV if the encoder isn't available.
    private static func audioFile(_ samples: [Float], named name: String) -> URL? {
        guard !samples.isEmpty, let fmt = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1),
              let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
        let peak = max(samples.map(abs).max() ?? 1, 0.0001)
        let g = min(1, 0.85 / peak)
        buf.frameLength = AVAudioFrameCount(samples.count)
        for i in samples.indices { buf.floatChannelData![0][i] = samples[i] * g }
        let dir = folder()
        let m4a = dir.appendingPathComponent(safe(name) + ".m4a")
        if write(buf, to: m4a, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100,
                                          AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 128_000]) { return m4a }
        let wav = dir.appendingPathComponent(safe(name) + ".wav")
        if write(buf, to: wav, settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
                                          AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false]) { return wav }
        return nil
    }

    /// The file is finished when the AVAudioFile goes away at the end of this function.
    private static func write(_ buf: AVAudioPCMBuffer, to url: URL, settings: [String: Any]) -> Bool {
        do {
            let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
            try file.write(from: buf)
            return true
        } catch {
            return false
        }
    }
}

/// What travels inside a .h96 file.
struct SharedFile: Codable {
    static let ext = "h96"
    static let type = UTType(exportedAs: "com.brucegao.halcyon96.file")

    var app = "Halcyon 96"
    var version = 1
    var name: String
    var kind: DiskFile.Kind
    var text: String
    var pixels: [UInt8]
    /// Paint flipbooks: the other frames and the speed.
    var frames: [[UInt8]]?
    var fps: Int?
    /// A pet coming to visit instead of a file.
    var visitor: PetDesign?

    init(_ f: DiskFile) {
        name = f.name; kind = f.kind; text = f.text; pixels = f.pixels; frames = f.frames; fps = f.fps
    }

    init(visitor: PetDesign) {
        name = visitor.name; kind = .text; text = ""; pixels = []; self.visitor = visitor
    }

    /// Reads a .h96 file someone sent and puts it on drive C:. Returns the new file.
    static func receive(_ url: URL) -> DiskFile? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(SharedFile.self, from: data) else { return nil }
        if let visitor = s.visitor {
            // A friend's pet: it walks on the taskbar for a while instead of becoming a file.
            // Like every file from outside, only what Halcyon could have made gets in.
            let pet = visitor.safe
            DispatchQueue.main.async { PetTrips.shared.welcome(pet) }
            return nil
        }
        let disk = Disk.shared
        let ext = s.kind.ext
        var name = Disk.dosName(s.name, ext: ext) ?? "SHARED.\(ext)"
        if let same = disk.named(name), same.kind == s.kind, same.pixels == s.pixels, same.text == s.text { return same }
        if disk.named(name) != nil { name = disk.uniqueName(name) }
        // A file from outside may be hand-edited or damaged: only accept what Halcyon could have made.
        var pixels = s.pixels
        var frames: [[UInt8]]?
        switch s.kind {
        case .picture:
            let n = PicPalette.size * PicPalette.size
            guard pixels.count == n else { return nil }
            pixels = pixels.map { $0 % UInt8(PicPalette.count) }
            let more = (s.frames ?? []).prefix(3).filter { $0.count == n }.map { $0.map { $0 % UInt8(PicPalette.count) } }
            frames = more.isEmpty ? nil : Array(more)
        case .level:
            guard pixels.count == QuestLevel.w * QuestLevel.h else { return nil }
            let top = UInt8(QTile.allCases.count - 1)
            pixels = pixels.map { min($0, top) }
        case .tune:
            guard pixels.count >= Tune.rows * Tune.steps else { return nil }
            pixels = Tune(bytes: pixels).bytes
        case .text:
            pixels = []
        }
        var f = DiskFile(name: name, kind: s.kind, text: String(s.text.prefix(20_000)), pixels: pixels)
        if frames != nil { f.frames = frames; f.fps = min(12, max(1, s.fps ?? 4)) }
        disk.write(f)
        return f
    }
}

// MARK: - share pictures

/// A Paint picture in a Halcyon window, big and crisp.
struct SharedPicture: View {
    let name: String
    let pixels: [UInt8]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Sprite(rows: PixelArt.pictureFile, pixel: 1.5)
                Text(T("{0} - Paint", name)).font(.halcyon(bold: true)).foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 6)
            .frame(height: 28)
            .background(UI.teal)
            Canvas { ctx, size in
                let n = PicPalette.size
                let p = size.width / CGFloat(n)
                guard pixels.count == n * n else { return }
                for y in 0..<n {
                    for x in 0..<n {
                        ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p + 0.02, height: p + 0.02)),
                                 with: .color(PicPalette.colors[Int(pixels[y * n + x]) % PicPalette.count]))
                    }
                }
            }
            .frame(width: 384, height: 384)
            .padding(UI.px * 2)
            .bevel(.sunken, fill: .white)
            .padding(.top, 6)
            Text(T("Made with Halcyon 96")).font(.halcyon()).foregroundStyle(UI.shadow)
                .padding(.vertical, 6)
        }
        .padding(UI.px * 3)
        .bevel(.raised)
        .padding(16)
        .background(UI.desktop)
    }
}

/// The Pixel Pet's ID card.
struct PetCard: View {
    let pet: Pet

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Sprite(rows: PixelArt.pet, pixel: 1)
                Text(T("Pixel Pet ID Card")).font(.halcyon(bold: true)).foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 6)
            .frame(height: 28)
            .background(UI.teal)
            HStack(alignment: .top, spacing: 12) {
                // Standing on the floor, so even a grown-up pet fits in the frame.
                ZStack(alignment: .bottom) {
                    RoomBackdrop(night: false, dim: false)
                    PetSprite(design: Holiday.dress(pet.design), mood: .happy, pixel: 6 * pet.pixelScale).padding(.bottom, 8)
                }
                .frame(width: 150, height: 150)
                .clipped()
                .overlay(BevelBorder(style: .sunken))
                VStack(alignment: .leading, spacing: 6) {
                    Text(pet.design.name).font(.halcyon(1.6, bold: true))
                    row(T("Pet Level"), "\(pet.level) \u{00b7} \(pet.stage)")
                    row(T("Body"), T(PetArt.bodies[pet.design.body % PetArt.bodies.count].name))
                    row(T("Color"), T(PetArt.colors[pet.design.color % PetArt.colors.count].name))
                    row(T("Hatched"), formatDate(pet.born, "yyyyMMMd"))
                    row(T("Age"), dayCount(pet.days))
                }
                .foregroundStyle(UI.ink)
                .frame(width: 170, alignment: .leading)
            }
            .padding(10)
            Text(T("Halcyon 96 \u{00b7} Pixel Pet")).font(.halcyon()).foregroundStyle(UI.shadow).padding(.bottom, 8)
        }
        .padding(UI.px * 3)
        .bevel(.raised)
        .padding(16)
        .background(UI.desktop)
    }

    private func row(_ a: String, _ b: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(a).font(.halcyon()).foregroundStyle(UI.shadow)
            Text(b).font(.halcyon(bold: true))
        }
    }
}
