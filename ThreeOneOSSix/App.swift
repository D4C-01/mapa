import SwiftUI
import UIKit
import AudioToolbox

@main
struct ThreeOneOSSixApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var patchDraftCoordinator = PatchDraftCoordinator()
    @StateObject private var fileOperationCoordinator = FileOperationCoordinator()
    @StateObject private var patchStore = PatchProjectStore()
    @StateObject private var repositoryStore = PackageRepositoryStore()
    @StateObject private var migrationTaskCenter = MigrationTaskCenter()
    @State private var hasEntered = false
    @State private var showIntro = true
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.english.rawValue
    @AppStorage("app.colorScheme") private var colorSchemeKey = "system"
    @State private var showOnboarding = OnboardingStore.shouldShow()
    @State private var showAttribution = false
    @State private var configImportError: String?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {
        // Seed the UI language before the first view body runs. `@AppStorage`
        // reads UserDefaults on every access, so a write here is visible to
        // the first render. A stored value always wins — see seedIfNeeded.
        LanguageResolver.seedIfNeeded()
        setupLogCapture()
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let appBuild = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        let cpu = DeviceCPU.cpuFamily.map { String(format: "0x%X", $0) } ?? "unknown"
        log("app: FILADELFIA \(appVersion) (\(appBuild)) launching — iOS \(AppInfo.osVersion) (\(AppInfo.osBuild)) \(AppInfo.machineName) cpu=\(cpu)")
        SandboxAccess.prepare()
        TempSpaceRegistry.purgeExpired()
        seedBundledPatches()
    }

    private func seedBundledPatches() {
        guard let root = try? PatchProjectLibrary.packageRootURL() else { return }
        let fm = FileManager.default
        // Patches shipped inside the app (BundledPatches folder). Both the
        // legacy .3105 and the current .3106 extension share one on-disk
        // format, so seed either. Fully local: copied into the on-device
        // package store at first launch, applied/restored offline.
        var bundled: [URL] = []
        for ext in ["3105", "3106"] {
            bundled += Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: "BundledPatches") ?? []
            bundled += Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? []
        }
        guard !bundled.isEmpty else { return }
        for src in bundled {
            let dest = root.appendingPathComponent(src.lastPathComponent)
            if fm.fileExists(atPath: dest.path) {
                let srcSize = (try? fm.attributesOfItem(atPath: src.path)[.size] as? Int64) ?? 0
                let destSize = (try? fm.attributesOfItem(atPath: dest.path)[.size] as? Int64) ?? 0
                if srcSize != destSize {
                    try? fm.removeItem(at: dest)
                    try? fm.copyItem(at: src, to: dest)
                }
            } else {
                try? fm.copyItem(at: src, to: dest)
            }
        }
    }


    private var language: AppLanguage {
        AppLanguage(rawValue: languageCode) ?? .english
    }

    private var preferredScheme: ColorScheme? {
        switch colorSchemeKey {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private func importConfigPackage(at url: URL) {
        do {
            _ = try MigrationConfigBackupService.importPackage(at: url)
            migrationTaskCenter.refreshStoredSets()
            configImportError = nil
            log("migration: config package imported — \(url.lastPathComponent)")
        } catch {
            log("migration: config package import failed — \(error)")
            configImportError = language.errorText(error)
        }
    }

    /// GestaltX #133: a share extension may drop packages into the App Group
    /// inbox without delivering an onOpenURL callback. Read whichever App
    /// Group the side-loaded build was actually signed with.
    private func importSharedConfigPackages() {
        guard let group = SandboxAccess.appGroup,
              let inbox = FileManager.default
                .containerURL(forSecurityApplicationGroupIdentifier: group)?
                .appendingPathComponent("SharedConfigInbox", isDirectory: true) else { return }
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: inbox,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []
        for url in urls where url.pathExtension.lowercased()
            == MigrationConfigBackupService.packageExtension {
            importConfigPackage(at: url)
            try? FileManager.default.removeItem(at: url)
        }
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if hasEntered {
                    ContentView()
                        .environmentObject(appState)
                        .environmentObject(patchDraftCoordinator)
                        .environmentObject(fileOperationCoordinator)
                        .environmentObject(patchStore)
                        .environmentObject(repositoryStore)
                        .environmentObject(migrationTaskCenter)
                        .environment(\.appLanguage, language)
                        .environment(\.locale, language.locale)
                        .preferredColorScheme(AppDesign.colorScheme ?? preferredScheme)
                        .environment(\.isStageCovered, showOnboarding)
                        .opacity(showOnboarding ? 0 : 1)
                        .allowsHitTesting(!showOnboarding)
                } else {
                    // Without a license the main UI is never built, so the view
                    // tree and VoiceOver cannot reach it behind the login screen.
                    AppCanvas()
                        .preferredColorScheme(AppDesign.colorScheme ?? preferredScheme)
                }

                if showOnboarding {
                    OnboardingView {
                        OnboardingStore.markCompleted()
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
                            showOnboarding = false
                        }
                        appState.detectSupport()
                    }
                    .environment(\.appLanguage, language)
                    .environment(\.locale, language.locale)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .opacity.combined(with: .scale(scale: 0.98))
                    )
                    .zIndex(1)
                }

                if !showOnboarding && !hasEntered && showIntro {
                    FiladelfiaIntroView {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                            showIntro = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(3)
                }

                if !showOnboarding && !hasEntered && !showIntro {
                    LicenseActivationView(onEnter: {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) { hasEntered = true }
                    })
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(2)
                }
            }
            .displayIdentityAttribution(isPresented: $showAttribution, enabled: !showOnboarding)
            .sheet(isPresented: $showAttribution) {
                DisplayAttributionSheet()
            }
            .alert(
                language.text("config.import_error.title"),
                isPresented: .init(
                    get: { configImportError != nil },
                    set: { if !$0 { configImportError = nil } }
                )
            ) {
                Button(language.text("common.ok"), role: .cancel) {
                    configImportError = nil
                }
            } message: {
                Text(configImportError ?? "")
            }
            .onAppear {
                if !showOnboarding {
                    appState.detectSupport()
                }
                migrationTaskCenter.refreshPendingResumes()
                importSharedConfigPackages()
            }
            .onChange(of: scenePhase) { phase in
                guard phase == .active, !showOnboarding else { return }
                appState.detectSupport()
            }
            .onOpenURL { url in
                // Config backup packages (.3106cfg) route to the migration
                // importer; everything else stays on the patch-package path.
                if url.isFileURL,
                   url.pathExtension.lowercased() == MigrationConfigBackupService.packageExtension {
                    importConfigPackage(at: url)
                    return
                }
                patchDraftCoordinator.presentImport(url)
            }
        }
    }
}

private struct FiladelfiaIntroView: View {
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reveal = false
    @State private var glow = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RadialGradient(colors: [Color.blue.opacity(glow ? 0.34 : 0.10), Color(red: 0.02, green: 0.16, blue: 0.48).opacity(0.18), .clear], center: .center, startRadius: 5, endRadius: 300)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(.white.opacity(glow ? 0.45 : 0.12), lineWidth: 1)
                        .frame(width: 118, height: 118)
                        .scaleEffect(glow ? 1.16 : 0.78)
                        .opacity(glow ? 0 : 1)
                    Text("D")
                        .font(.system(size: 82, weight: .black, design: .rounded))
                        .foregroundStyle(Color(red: 0.08, green: 0.32, blue: 0.82))
                        .shadow(color: Color.blue.opacity(glow ? 0.95 : 0.45), radius: glow ? 28 : 10)
                        .scaleEffect(reveal ? 1 : 0.72)
                        .opacity(reveal ? 1 : 0)
                }
                Text("DARK RESET")
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .tracking(4)
                    .foregroundStyle(Color(red: 0.10, green: 0.36, blue: 0.88))
                    .opacity(reveal ? 1 : 0)
                    .offset(y: reveal ? 0 : 10)
            }
        }
        .onAppear {
            AudioServicesPlaySystemSound(1104)
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.55)) { reveal = true }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.75)) { glow = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.5 : 1.35)) {
                onFinished()
            }
        }
    }
}

class AppState: ObservableObject {
    @Published var exploitStatus: ExploitStatus = .notStarted
    @Published var unsupportedMessage: String?

    /// Same storage key as the `@AppStorage` in `ThreeOneOSSixApp`. AppState
    /// is a plain class, so it cannot read the struct's property directly —
    /// it resolves the language from the shared defaults instead.
    private var language: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: AppLanguage.storageKey) ?? "")
            ?? .english
    }
    @Published var kernelExploitRunning = false

    var kernelExploitApplicable: Bool {
        KernelExploit.isApplicable(
            major: AppInfo.versionTuple.major,
            minor: AppInfo.versionTuple.minor,
            patch: AppInfo.versionTuple.patch,
            build: AppInfo.osBuild,
            isA10: DeviceCPU.isA10
        )
    }

    var isSupported: Bool { unsupportedMessage == nil }

    func detectSupport() {
        let v = AppInfo.versionTuple
        let supported = ExploitSupportPolicy.isSupported(
            major: v.major,
            minor: v.minor,
            patch: v.patch,
            build: AppInfo.osBuild,
            isA10: DeviceCPU.isA10
        )
#if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--simulate-access") {
            exploitStatus = .success(method: "Simulator preview")
        }
#endif

        if !supported {
            // The explanation lives in RejectionReason so onboarding can show
            // the identical copy without a second hand-maintained copy drifting
            // the moment a version boundary moves.
            if let reason = RejectionReason.make(
                major: v.major,
                minor: v.minor,
                patch: v.patch,
                build: AppInfo.osBuild,
                osVersion: "iOS \(AppInfo.osVersion) (\(AppInfo.osBuild))",
                isA10: DeviceCPU.isA10
            ) {
                unsupportedMessage = language.text(reason.key, reason.arguments)
            }
        }
        if let unsupportedMessage {
            exploitStatus = .unsupported(unsupportedMessage)
            return
        }

        let applicable = KernelExploit.isApplicable(
            major: v.major,
            minor: v.minor,
            patch: v.patch,
            build: AppInfo.osBuild,
            isA10: DeviceCPU.isA10
        )
        guard applicable else { return }

        refreshKernelExploitStatus()
        autoRunKernelExploitIfNeeded()
    }

    /// 3.2.6 ran the chain at launch; 3.2.7 moved it behind a banner whose
    /// NavigationLink could not navigate, so many users never ran it at all
    /// (the 3.2.8-34 beta log contains no `app: running …` line). Auto-run is
    /// back for the kernel backend only: once per launch, never after a
    /// settled failure (a tap on the banner still retries).
    private var autoRunAttempted = false

    private func autoRunKernelExploitIfNeeded() {
        guard SandboxAccess.backend == .kernel,
              !autoRunAttempted,
              !kernelExploitRunning,
              !exploitStatus.isSuccess,
              !exploitStatus.isFailed else { return }
        autoRunAttempted = true
        log("app: starting kernel exploit automatically")
        runKernelExploitIfNeeded()
    }

    /// True when the app should offer the Unlock screen: a kernel backend that
    /// has not succeeded yet. Deliberately excludes a settled failure — retrying
    /// automatically after a failure would recreate the silent loop this change
    /// removed. The user re-opens Unlock explicitly to try again.
    var needsUnlock: Bool {
        ExploitSupportPolicy.requiresExplicitUnlock(
            isKernelBackend: SandboxAccess.backend == .kernel,
            hasAccess: exploitStatus.isSuccess
        )
    }

    private func refreshKernelExploitStatus() {
        guard !kernelExploitRunning else { return }

        // iOS < 26: kernel R/W success persists (no sandbox probe)
        // iOS >= 26: verify full sandbox escape is still active
        if KernelExploit.requiresSandboxEscape {
            if KernelExploit.hasSandboxAccess() {
                if !exploitStatus.isSuccess {
                    exploitStatus = .success(method: SandboxAccess.backend.displayName)
                    log("app: existing \(SandboxAccess.backend.displayName) access is still active")
                }
            } else if exploitStatus.isSuccess {
                exploitStatus = .notStarted
                log("app: sandbox access is no longer active")
            }
        }
    }

    func runKernelExploitIfNeeded() {
        refreshKernelExploitStatus()
        // A tap is an explicit retry. The old `!exploitStatus.isFailed` guard
        // silently swallowed every tap after a failure while the orange banner
        // kept asking the user to tap — the 3.2.7 no-op on iOS 17.5.1.
        guard ExploitRetryPolicy.canStart(
            isRunning: kernelExploitRunning,
            isSuccess: exploitStatus.isSuccess
        ) else { return }
        if exploitStatus.isFailed {
            log("app: retrying kernel chain after a previous failure")
        }
        kernelExploitRunning = true
        exploitStatus = .notStarted
        let backend = SandboxAccess.backend
        log("app: running \(backend.displayName) access setup on background...")
        DispatchQueue.global(qos: .userInitiated).async {
            let method = KernelExploit.runReportingVerdict()
            DispatchQueue.main.async {
                self.kernelExploitRunning = false
                if let method = method {
                    self.exploitStatus = .success(method: method)
                    log("app: \(method) access active")
                } else {
                    self.exploitStatus = .failed(method: backend.displayName, code: -1)
                    if backend == .worseQuery && !SandboxAccess.hasAppGroup {
                        log("app: worse_query needs an App Group; re-sign with a tool that provides one")
                    } else {
                        log("app: \(backend.displayName) setup failed — tap retry to run the chain again")
                    }
                }
            }
        }
    }
}
