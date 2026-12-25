import SwiftUI

@main
struct HalcyonApp: App {
    init() {
        Lang.current = Lang.resolve(Prefs.shared.language)
        PetVault.language = Lang.current
        Edition.current = Edition.resolve()
        UI.registerFonts()
        DispatchQueue.global(qos: .utility).async { PetVault.shareFonts() }
        Sound.shared.warmUp()
        // The first launch with folders tidies the desktop, before any view reads it.
        _ = Folders.shared
        // Before the BIOS screen, so it can show today's Uptime.
        DayRoutine.run()
        Goals.catchUp()
        SectorGame.startClassicRecords()
        HallOfFame.refreshLegendsOnce()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .preferredColorScheme(.light)
        }
    }
}

/// Power states of the machine: POST → splash → desktop → shut down.
struct RootView: View {
    enum Phase: Equatable { case post, splash, desktop, shuttingDown, off }

    @StateObject private var desk = DesktopModel()
    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var idle = IdleWatch.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var phase: Phase = Prefs.flag("fastboot") ? .desktop : .post
    @State private var bootID = 0
    /// A .h96 file someone sent, waiting for the desktop.
    @State private var pendingOpen: UUID?
    /// A program to open once the desktop is up (the widget opens Pixel Pet).
    @State private var pendingApp: AppKind?
    /// The CRT power effect playing now: switching on (at boot) or off (at shut down), and when it began.
    @State private var crtPower: (on: Bool, start: Date)?

    var body: some View {
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            let screen = CGSize(width: geo.size.width + insets.leading + insets.trailing,
                                height: geo.size.height + insets.top + insets.bottom)
            ZStack(alignment: .topLeading) {
                Color.black
                switch phase {
                case .post:
                    PostScreen(insets: insets) { phase = .splash }
                        .id(bootID)
                case .splash:
                    SplashScreen { enterDesktop() }
                case .desktop:
                    DesktopView(screen: screen, insets: insets)
                        .transition(.opacity)
                case .shuttingDown:
                    ShuttingDownScreen { phase = .off }
                case .off:
                    SafeToTurnOffScreen { reboot() }
                }
                if idle.showing && phase == .desktop {
                    ScreenSaverView(kind: idle.preview ?? prefs.saver)
                        .frame(width: screen.width, height: screen.height)
                        .zIndex(200_000)
                }
                if prefs.crt {
                    CRTOverlay()
                        .frame(width: screen.width, height: screen.height)
                        .zIndex(300_000)
                    if let power = crtPower {
                        CRTPower(on: power.on, start: power.start)
                            .frame(width: screen.width, height: screen.height)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                            .zIndex(300_001)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.6), value: idle.showing)
            // Any touch anywhere counts as activity for the screen saver.
            .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in idle.touch() })
            .frame(width: screen.width, height: screen.height)
            .ignoresSafeArea()
        }
        .ignoresSafeArea(.keyboard)
        .environmentObject(desk)
        .environmentObject(prefs)
        .onAppear {
            desk.onPower = { action in
                switch action {
                case .shutDown:
                    idle.disarm()
                    Sound.shared.stopLoop()
                    Sound.shared.play(.shutdown)
                    withAnimation(.easeIn(duration: 0.3)) { phase = .shuttingDown }
                case .restart:
                    idle.disarm()
                    Sound.shared.stopLoop()
                    Sound.shared.play(.shutdown)
                    desk.closeAll()
                    reboot()
                }
            }
            if phase == .desktop { startDesktop() }
            if phase == .post { crtPowerEffect(on: true) }
        }
        // The CRT picture pops on at every boot and shrinks to a dot when it's safe to turn off.
        .onChange(of: phase) { _, p in
            if p == .post { crtPowerEffect(on: true) }
            if p == .off { crtPowerEffect(on: false) }
        }
        .onChange(of: scenePhase) { _, p in
            switch p {
            case .active:
                PetStore.shared.reload()
                PetStore.shared.tick()
                PetAntics.shared.cameBack()
                PetTrips.shared.cameBack()
                PetTrips.shared.check()
                if DayRoutine.run() > 0 && phase == .desktop { DayRoutine.announce() }
                if phase == .desktop { WidgetTip.offerOnce() }
            case .background:
                PetAntics.shared.wentAway()
                PetTrips.shared.wentAway()
                Reminders.schedule(pet: PetStore.shared.pet, pace: PetStore.pace)
            default: break
            }
        }
        // Midnight (or a time-zone change) while Halcyon is open still starts a new day.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            if DayRoutine.run() > 0 && phase == .desktop { DayRoutine.announce() }
        }
        .onOpenURL { url in
            // halcyon96://pet comes from the Home Screen widget; files come from Messages, AirDrop or Files.
            if url.scheme == "halcyon96" {
                if phase == .desktop { desk.open(.pet) } else { pendingApp = .pet }
                return
            }
            guard let f = SharedFile.receive(url) else { return }
            if phase == .desktop { desk.open(f.kind.app, file: f.id) } else { pendingOpen = f.id }
        }
    }

    private func enterDesktop() {
        withAnimation(.easeOut(duration: 0.4)) { phase = .desktop }
        startDesktop()
    }

    private func startDesktop() {
        idle.touch()
        idle.arm()
        DayRoutine.announce()
        // A cold start after hours away counts as coming back too (the pet may have gone exploring).
        PetTrips.shared.cameBack()
        PetTrips.shared.check()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if let kind = Prefs.arg("showSaver") { idle.show(kind); return }
            if let id = pendingOpen, let f = Disk.shared.file(id) {
                pendingOpen = nil
                desk.open(f.kind.app, file: f.id)
            } else if let k = pendingApp {
                pendingApp = nil
                desk.open(k)
            } else if let app = Prefs.arg("open"), let k = AppKind(rawValue: app), k != .folder {
                desk.open(k)
            } else if prefs.showWelcome {
                desk.open(.welcome)
            }
            #if DEBUG
            if Prefs.flag("hiccup") { desk.hiccup = true }
            #endif
        }
        // After the letters and the Welcome window have had their moment.
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { WidgetTip.offerOnce() }
    }

    /// Plays the tube switching on or off, then lets go of the screen: on shut down the dark
    /// tube fades away gently to show "It's now safe to turn off" instead of popping off.
    private func crtPowerEffect(on: Bool) {
        let start = Date()
        crtPower = (on, start)
        DispatchQueue.main.asyncAfter(deadline: .now() + CRTPower.length + (on ? 0.1 : 0.5)) {
            guard crtPower?.start == start else { return }
            withAnimation(.easeOut(duration: on ? 0.15 : 0.9)) { crtPower = nil }
        }
    }

    private func reboot() {
        // A new language and a new edition take effect here, on the next boot.
        Lang.current = Lang.resolve(prefs.language)
        PetVault.language = Lang.current
        Edition.current = Edition.resolve()
        desk.closeAll()
        bootID += 1
        phase = .post
    }
}
