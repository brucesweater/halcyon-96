import SwiftUI
import PhotosUI
import UIKit

/// Pixel Camera: take a photo or pick one from the library, and Halcyon turns it into a
/// 48×48 picture in Paint's colours (32 of them with the Halcyon Color 32 graphics card).
struct PixelCameraView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var wallet = Wallet.shared
    @State private var source: UIImage?
    @State private var pixels: [UInt8]?
    @State private var item: PhotosPickerItem?
    @State private var camera = false
    @State private var dots = true
    @State private var bright = 0
    @State private var contrast = 0
    @State private var savedID: UUID?
    @State private var dialog: DialogSpec?

    private var hasCamera: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                if let p = pixels {
                    PicCanvas(pixels: p, cell: 6)
                } else {
                    VStack(spacing: 10) {
                        Sprite(rows: PixelArt.camera, pixel: 4)
                        Text(T("Take a photo or choose one, and Halcyon will turn it into pixel art.")).font(.halcyon())
                            .foregroundStyle(Color(hex: 0xC6C6BE)).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 20)
                    }
                }
            }
            .frame(width: 288, height: 288)
            .background(Color(hex: 0x141414))
            .padding(UI.px * 2)
            .bevel(.sunken, fill: Color(hex: 0x141414))

            HStack(spacing: 6) {
                Button(hasCamera ? T("Take Photo") : T("No Camera")) { camera = true }
                    .disabled(!hasCamera)
                PhotosPicker(selection: $item, matching: .images, photoLibrary: .shared()) {
                    Text(T("Choose Photo"))
                }
                .buttonStyle(.retro(bold: true))
            }
            .buttonStyle(.retro)

            Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Text(T("Look")).font(.halcyon()).foregroundStyle(UI.ink)
                    HStack(spacing: 2) {
                        Button { dots = false; process() } label: { Text(T("Smooth")).padding(.horizontal, 6) }.buttonStyle(PressStyle(on: !dots))
                        Button { dots = true; process() } label: { Text(T("Dots")).padding(.horizontal, 6) }.buttonStyle(PressStyle(on: dots))
                    }
                }
                GridRow {
                    Text(T("Light")).font(.halcyon()).foregroundStyle(UI.ink)
                    stepper($bright)
                }
                GridRow {
                    Text(T("Contrast")).font(.halcyon()).foregroundStyle(UI.ink)
                    stepper($contrast)
                }
            }
            .disabled(source == nil)

            HStack(spacing: 4) {
                Button(T("Save")) { save { _ in } }
                Button(T("Paint")) { save { desk.open(.paint, file: $0) } }
                Button(T("Wallpaper")) { save { prefs.wallpaper = "pic:\($0.uuidString)"; Sound.shared.play(.click) } }
                Button(T("Share")) { if let p = pixels { Share.picture(DiskFile(name: "PHOTO.PIC", kind: .picture, pixels: p)) } }
            }
            .buttonStyle(.retro)
            .disabled(pixels == nil)

            Text(wallet.has("gfx") ? T("Using 32 colours (Halcyon Color 32).") : T("Using 16 colours. The Halcyon Color 32 card in the Store adds skin tones."))
                .font(.halcyon()).foregroundStyle(UI.shadow)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(8)
        .dialog($dialog)
        .onChange(of: item) {
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                    await MainActor.run { use(img) }
                }
            }
        }
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { img in
                camera = false
                if let img { use(img) }
            }
            .ignoresSafeArea()
        }
        .onAppear {
            #if DEBUG
            // -cameraTest YES: a made-up photo, for checking the pixel art on the simulator.
            if Prefs.flag("cameraTest") && source == nil { use(PhotoPixels.testImage()) }
            #endif
        }
    }

    private func stepper(_ v: Binding<Int>) -> some View {
        HStack(spacing: 4) {
            Button(T("\u{2212}")) { v.wrappedValue = max(-3, v.wrappedValue - 1); process() }
            Text(v.wrappedValue == 0 ? "0" : String(format: "%+d", v.wrappedValue)).font(.halcyon(bold: true)).foregroundStyle(UI.ink)
                .frame(width: 36, height: 26).bevel(.sunken, fill: UI.paper)
            Button(T("+")) { v.wrappedValue = min(3, v.wrappedValue + 1); process() }
        }
        .buttonStyle(.retro)
    }

    private func use(_ img: UIImage) {
        source = img
        bright = 0
        contrast = 0
        savedID = nil
        Sound.shared.play(.seek)
        process()
    }

    private func process() {
        guard let s = source else { return }
        pixels = PhotoPixels.make(s, colors: PicPalette.available, dots: dots, brightness: Double(bright), contrast: Double(contrast))
        savedID = nil
    }

    /// Saves once (asking for a name), then hands the file to `then`.
    private func save(then: @escaping (UUID) -> Void) {
        guard let p = pixels else { return }
        // Reuse the saved photo only while it's still on the disk (not moved to the Trash).
        if let id = savedID, let f = Disk.shared.file(id), !f.trashed { then(id); return }
        var k = 1
        while Disk.shared.named(String(format: "PHOTO%02d.PIC", k)) != nil && k < 99 { k += 1 }
        dialog = DialogSpec(title: T("Pixel Camera"), message: T("File name (8 letters or fewer):"), icon: PixelArt.camera,
                            field: String(format: "PHOTO%02d", k), buttons: [T("Save"), T("Cancel")]) { i, raw in
            guard i == 0, let n = Disk.dosName(raw, ext: "PIC") else { return }
            let disk = Disk.shared
            let name = disk.named(n) == nil ? n : disk.uniqueName(n)
            let f = DiskFile(name: name, kind: .picture, pixels: p)
            disk.write(f)
            savedID = f.id
            Sound.shared.play(.seek)
            Awards.earn("camera")
            Toasts.shared.show(T("Saved {0} to My Disk.", name), icon: PixelArt.pictureFile, open: .paint, file: f.id)
            then(f.id)
        }
    }
}

/// Turns a photo into a 48×48 picture in the palette, with or without dithering dots.
enum PhotoPixels {
    static func make(_ image: UIImage, colors: Int, dots: Bool, brightness: Double, contrast: Double) -> [UInt8] {
        let n = PicPalette.size
        // Square-crop the middle (the renderer also fixes the photo's rotation), then shrink.
        let side: CGFloat = 192
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let k = max(side / max(image.size.width, 1), side / max(image.size.height, 1))
            let w = image.size.width * k, h = image.size.height * k
            image.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
        var rgba = [UInt8](repeating: 0, count: n * n * 4)
        guard let cg = square.cgImage else { return [UInt8](repeating: 0, count: n * n) }
        // The context draws into rgba's memory, so it must only live inside this closure,
        // where that pointer is valid.
        let drawn = rgba.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        guard drawn else { return [UInt8](repeating: 0, count: n * n) }

        let gain = 1 + contrast * 0.18, lift = brightness * 18
        var px = [Double](repeating: 0, count: n * n * 3)
        for i in 0..<(n * n) {
            for c in 0..<3 { px[i * 3 + c] = (Double(rgba[i * 4 + c]) - 128) * gain + 128 + lift }
        }
        var out = [UInt8](repeating: 0, count: n * n)
        // Floyd-Steinberg, going back and forth along the rows, at 80% so it doesn't get too noisy.
        for y in 0..<n {
            let back = y % 2 == 1
            for xi in 0..<n {
                let x = back ? n - 1 - xi : xi
                let i = y * n + x
                let r = min(255, max(0, px[i * 3])), g = min(255, max(0, px[i * 3 + 1])), b = min(255, max(0, px[i * 3 + 2]))
                let v = PicPalette.nearest(r: Int(r), g: Int(g), b: Int(b), limit: colors)
                out[i] = v
                guard dots else { continue }
                let o = PicPalette.hex[Int(v)]
                let err = [r - Double(o >> 16 & 0xFF), g - Double(o >> 8 & 0xFF), b - Double(o & 0xFF)].map { $0 * 0.8 }
                let dir = back ? -1 : 1
                for (dx, dy, w) in [(dir, 0, 7.0), (-dir, 1, 3.0), (0, 1, 5.0), (dir, 1, 1.0)] {
                    let nx = x + dx, ny = y + dy
                    guard nx >= 0, nx < n, ny < n else { continue }
                    let j = ny * n + nx
                    for c in 0..<3 { px[j * 3 + c] += err[c] * w / 16 }
                }
            }
        }
        return out
    }

    /// A made-up portrait: sky, a face, a green shirt (debug only).
    static func testImage() -> UIImage {
        let s = CGSize(width: 600, height: 800)
        return UIGraphicsImageRenderer(size: s).image { c in
            let g = c.cgContext
            let colors = [UIColor(red: 0.45, green: 0.7, blue: 0.95, alpha: 1).cgColor, UIColor(red: 0.95, green: 0.8, blue: 0.6, alpha: 1).cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                g.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: s.height), options: [])
            }
            UIColor(red: 0.2, green: 0.55, blue: 0.3, alpha: 1).setFill()
            g.fillEllipse(in: CGRect(x: 80, y: 560, width: 440, height: 400))
            UIColor(red: 0.93, green: 0.76, blue: 0.62, alpha: 1).setFill()
            g.fillEllipse(in: CGRect(x: 170, y: 220, width: 260, height: 330))
            UIColor(red: 0.25, green: 0.16, blue: 0.1, alpha: 1).setFill()
            g.fillEllipse(in: CGRect(x: 160, y: 170, width: 280, height: 150))
            UIColor.black.setFill()
            g.fillEllipse(in: CGRect(x: 230, y: 350, width: 34, height: 34))
            g.fillEllipse(in: CGRect(x: 336, y: 350, width: 34, height: 34))
            UIColor(red: 0.8, green: 0.3, blue: 0.3, alpha: 1).setFill()
            g.fillEllipse(in: CGRect(x: 260, y: 450, width: 80, height: 30))
        }
    }
}

/// The iPhone's own camera screen, for Take Photo.
struct CameraPicker: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        if UIImagePickerController.isCameraDeviceAvailable(.front) { p.cameraDevice = .front }
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(done) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(_ done: @escaping (UIImage?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
