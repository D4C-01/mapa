import SwiftUI
import UIKit

struct FiladelfiaHomeView: View {
    @Environment(\.openScreen) private var openScreen
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @EnvironmentObject private var patchStore: PatchProjectStore
    let onOpenSettings: () -> Void
    let onOpenLogs: () -> Void

    // Which aim module is applied right now. Tapping a module flips it:
    // apply its bundled .3106 patch to Free Fire when off, restore the
    // original file when on. The state comes from the patch transaction
    // receipts on disk, never from memory only.
    @State private var activeModuleID: String?
    @State private var busyModuleID: String?
    @State private var pendingUnlockModuleID: String?
    @State private var moduleAlert: HomeModuleAlert?
    @State private var selectionNotice: HomeSelectionNotice?
    @Environment(\.appLanguage) private var language
    @State private var showActivationTutorial = false
    @State private var onlinePulse = false
    @Namespace private var selectionNoticeNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let homeTeal = Color(red: 0.06, green: 0.85, blue: 0.64)
    private let homeSurface = Color(white: 0.095)

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 14) {
                            topRow
                            if AppDesign.shows("home.character") {
                                hero(stageHeight: verticalSizeClass == .compact ? 152 : 216)
                            } else if AppDesign.shows("home.welcome") {
                                Button { showActivationTutorial = true } label: {
                                    WelcomeBannerCard()
                                }
                                .buttonStyle(CrystalPressStyle())
                                .frame(height: verticalSizeClass == .compact ? 152 : 216)
                                .padding(.horizontal, 18)
                            }
                            if AppDesign.shows("home.summary") { summary }
                            if AppDesign.shows("home.installed") {
                                if AppDesign.homeModules.isEmpty { functions } else { modules }
                            }
                        }
                        .padding(.bottom, 28)
                    }
                    .appBarSpace()
                    .onChange(of: activeModuleID) { _, moduleID in
                        guard let moduleID,
                              moduleID == "Aimdrag" || moduleID == "Pecho" else { return }
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.55)) {
                            proxy.scrollTo("module-preview", anchor: .bottom)
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .bottom) {
                GlassEffectContainer(spacing: 12) {
                    if let notice = selectionNotice {
                        HomeSelectionGlassNotice(notice: notice)
                            .glassEffectID("home-selection-notice", in: selectionNoticeNamespace)
                            .glassEffectTransition(reduceMotion ? .identity : .materialize)
                            .transition(reduceMotion ? .opacity : .asymmetric(
                                insertion: .offset(y: 14)
                                    .combined(with: .scale(scale: 0.94, anchor: .bottom))
                                    .combined(with: .opacity),
                                removal: .opacity.combined(with: .scale(scale: 0.98, anchor: .bottom))
                            ))
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, AppTabBar.height + 24)
                .allowsHitTesting(false)
            }
            .task(id: selectionNotice?.id) {
                guard selectionNotice != nil else { return }
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { selectionNotice = nil }
            }
            .onAppear {
                // First launch seeds the bundled patches after the store
                // finished its initial load; pick them up here.
                if patchStore.items.isEmpty, !patchStore.isBusy {
                    patchStore.reload()
                }
                refreshActiveModule()
            }
            .onChange(of: patchItemSignature) { _, _ in
                refreshActiveModule()
                continuePendingUnlockIfReady()
            }
            .alert(item: $moduleAlert) { alert in
                Alert(
                    title: Text(alert.title),
                    message: Text(alert.message),
                    dismissButton: .default(Text(language.text("common.ok")))
                )
            }
            .sheet(isPresented: $showActivationTutorial) {
                ActivationTutorialPortal()
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                    .preferredColorScheme(.dark)
            }
        }
    }

    private var topRow: some View {
        HStack(spacing: 12) {
            DarkResetParticleLogo(size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(AppTheme.appName)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(AppTheme.text(in: "home"))
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                        .scaleEffect(onlinePulse ? 1.18 : 0.82)
                        .shadow(color: .green.opacity(onlinePulse ? 0.95 : 0.38), radius: onlinePulse ? 7 : 2)
                    Text(AppDesign.text("home.status", "Activo")).foregroundStyle(AppTheme.status)
                    Text(AppDesign.text("home.subtitle", "Free Fire")).foregroundStyle(AppTheme.muted(in: "home"))
                }
                .font(.caption.weight(.semibold))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Spacer(minLength: 6)
            Button(action: onOpenSettings) {
                Image(systemName: "person.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background { DarkCrystalSurface(radius: 100) }
            }
            .buttonStyle(FiladelfiaHomeButtonStyle(color: .white))
            .accessibilityLabel("Perfil y ajustes")
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                onlinePulse = true
            }
        }
    }

    private func hero(stageHeight: CGFloat) -> some View {
        VStack(spacing: -22) {
            ZStack(alignment: .topLeading) {
                AppStage(height: stageHeight, word: nil)
                Text(AppDesign.text("home.stageLabel", "PERSONAJE 3D"))
                    .font(.caption.weight(.heavy))
                    .tracking(1.5)
                    .foregroundStyle(AppTheme.muted(in: "home"))
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
            }
            if AppDesign.shows("home.skinsButton"), AppDesign.tab("skins")?.hidden != true {
                Button { openScreen("skins") } label: {
                    Label(AppDesign.text("home.skins", "Cambiar skin"), systemImage: "tshirt.fill")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 26)
                        .frame(height: 54)
                        .background { DarkCrystalSurface(radius: 100) }
                }
                .buttonStyle(FiladelfiaHomeButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Aim modules (the design's reversible toggles)

    private var modules: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(AppDesign.text("home.installed", "MÓDULOS DE ENFOQUE VISUAL"))
                .font(.caption.weight(.heavy))
                .tracking(1.2)
                .foregroundStyle(AppTheme.muted(in: "home"))
                .padding(.horizontal, 4)
                .padding(.bottom, 2)
            ForEach(AppDesign.homeModules) { module in
                moduleRow(module)
            }
            if activeModuleID == "Aimdrag" {
                Image("AimdragPreview").resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.42), lineWidth: 1))
                    .shadow(color: .white.opacity(0.34), radius: 18, y: 4)
                    .id("module-preview")
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if activeModuleID == "Pecho" {
                Image("ChestPreview").resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.42), lineWidth: 1))
                    .shadow(color: .white.opacity(0.34), radius: 18, y: 4)
                    .id("module-preview")
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 72)
    }

    private func moduleRow(_ module: AppDesign.Module) -> some View {
        let isOn = activeModuleID == module.id
        let item = moduleItems[module.id]
        let isLocked = item?.isLocked ?? false
        let isMissing = item == nil
        let isBusy = busyModuleID == module.id
        let face = RoundedRectangle(cornerRadius: 17, style: .continuous)
        return Button {
            toggle(module)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    DarkCrystalSurface(radius: 100, selected: isOn)
                    Image(systemName: module.icon ?? "scope")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color.white)
                }
                .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 3) {
                    Text(module.name)
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(Color.white)
                    if let detail = module.detail {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(Color(white: 0.70))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                Spacer(minLength: 8)
                if isBusy {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                        .frame(width: 54, height: 30)
                } else if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white.opacity(0.62))
                        .frame(width: 54, height: 30)
                } else if isMissing {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(width: 54, height: 30)
                } else {
                    DarkCrystalSwitch(isOn: isOn)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                DarkCrystalSurface(radius: 20, selected: isOn)
            }
            .overlay {
                if !reduceMotion {
                    GeometryReader { size in
                        LinearGradient(colors: [.clear, .white.opacity(0.09), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: 48, height: size.size.height * 2)
                            .rotationEffect(.degrees(18))
                            .offset(x: isOn ? size.size.width + 64 : -80, y: -size.size.height / 2)
                    }
                    .clipShape(face)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.36), value: isOn)
            .contentShape(Rectangle())
        }
        .buttonStyle(FiladelfiaHomeButtonStyle(color: .white))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }

    /// Bundled package for every Home module.
    private var moduleItems: [String: PatchLibraryItem] {
        HomeModulePatchService.resolve(modules: AppDesign.homeModules, items: patchStore.items)
    }

    /// Changes whenever a package is added, unlocked or removed.
    private var patchItemSignature: String {
        patchStore.items
            .map { "\($0.id.uuidString):\($0.isLocked ? "locked" : "open")" }
            .joined(separator: "|")
    }

    /// Reads the real state from the transaction receipts on disk.
    private func refreshActiveModule() {
        activeModuleID = HomeModulePatchService.activeModuleID(
            modules: AppDesign.homeModules,
            items: patchStore.items
        )
    }

    /// Tapping a module writes its patch into Free Fire; tapping the active
    /// one restores the original file. Home modules are exclusive: turning one
    /// on restores whatever other bundled patch was applied first.
    private func toggle(_ module: AppDesign.Module) {
        guard busyModuleID == nil else { return }
        guard let item = moduleItems[module.id] else {
            moduleAlert = HomeModuleAlert(
                title: module.name,
                message: language.text("home.module.no_patch")
            )
            return
        }
        if item.isLocked {
            pendingUnlockModuleID = module.id
            patchStore.requestUnlock(for: item)
            return
        }
        let wasOn = activeModuleID == module.id
        var seen = Set<UUID>()
        let bundled = moduleItems.values.filter { seen.insert($0.id).inserted }
        busyModuleID = module.id
        Task.detached(priority: .userInitiated) {
            do {
                if wasOn {
                    try HomeModulePatchService.deactivate(item: item)
                } else {
                    try HomeModulePatchService.activate(item: item, releasing: bundled)
                }
                await MainActor.run {
                    busyModuleID = nil
                    refreshActiveModule()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.82)) {
                        selectionNotice = HomeSelectionNotice(title: module.name, selected: !wasOn)
                    }
                }
            } catch {
                await MainActor.run {
                    busyModuleID = nil
                    refreshActiveModule()
                    moduleAlert = HomeModuleAlert(
                        title: module.name,
                        message: errorMessage(for: error)
                    )
                }
            }
        }
    }

    /// After the password sheet unlocks the pending module, apply it right away.
    private func continuePendingUnlockIfReady() {
        guard let moduleID = pendingUnlockModuleID,
              let item = moduleItems[moduleID],
              !item.isLocked,
              let module = AppDesign.homeModules.first(where: { $0.id == moduleID }) else { return }
        pendingUnlockModuleID = nil
        toggle(module)
    }

    private func errorMessage(for error: Error) -> String {
        if let patchError = error as? PatchPackageError {
            if let argument = patchError.localizationArgument {
                return language.text(patchError.localizationKey, argument)
            }
            return language.text(patchError.localizationKey)
        }
        if let failure = error as? HomeModulePatchService.Failure {
            return language.text(failure.key)
        }
        return language.text("patch.error.apply")
    }

    // MARK: - Summary

    @ViewBuilder
    private var summary: some View {
        if AppDesign.layout("home") == "list" {
            HStack(spacing: 0) {
                fact(licenseTime.value, licenseTime.unit)
                Divider().frame(height: 38)
                fact("\(patchStore.items.count)", AppDesign.text("home.functions", "Funciones"))
                Divider().frame(height: 38)
                fact(AppInfo.osVersion, "iOS")
            }
            .padding(.vertical, 18)
            .appCard(24)
            .padding(.horizontal, 18)
        } else if AppDesign.layout("home") == "wide" {
            VStack(spacing: 12) {
                Button(action: onOpenSettings) {
                    HStack(spacing: 18) {
                        AppRing(progress: 1, value: licenseTime.value, caption: licenseTime.unit, width: 8)
                            .frame(width: 96, height: 96)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(AppDesign.text("home.license", "Tu licencia")).font(.title2.weight(.heavy)).foregroundStyle(AppTheme.text(in: "home"))
                            Text("iOS \(AppInfo.osVersion) · \(AppInfo.displayMachineName)").font(.subheadline).foregroundStyle(AppTheme.muted(in: "home"))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                    .padding(18)
                    .appCard(28)
                }
                Button { openScreen("functions") } label: {
                    HStack(spacing: 12) {
                        Text("\(patchStore.items.count)").font(.system(size: 34, weight: .heavy)).monospacedDigit()
                        Text(AppDesign.text("home.functions", "Funciones")).font(.headline.weight(.bold)).lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").font(.system(size: 16, weight: .heavy))
                    }
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 20)
                    .frame(height: 76)
                    .background(homeTeal, in: RoundedRectangle(cornerRadius: AppTheme.corner(28, in: "home"), style: .continuous))
                }
            }
            .buttonStyle(FiladelfiaHomeButtonStyle())
            .padding(.horizontal, 18)
        } else {
            HStack(spacing: 12) {
                Button(action: onOpenSettings) {
                    VStack(spacing: 14) {
                        AppRing(progress: 1, value: licenseTime.value, caption: licenseTime.unit)
                            .frame(width: 128, height: 128)
                        Text(AppDesign.text("home.license", "Tu licencia"))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.text(in: "home"))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 212)
                    .appCard(28)
                }
                .buttonStyle(FiladelfiaHomeButtonStyle())
                VStack(spacing: 12) {
                    Button { openScreen("functions") } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack {
                                Text("\(patchStore.items.count)").font(.system(size: 42, weight: .heavy)).monospacedDigit()
                                Spacer()
                                Image(systemName: "arrow.up.right").font(.system(size: 16, weight: .heavy))
                            }
                            Spacer(minLength: 0)
                            Text(AppDesign.text("home.functions", "Funciones")).font(.subheadline.weight(.bold)).lineLimit(1)
                        }
                        .foregroundStyle(Color.black)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 122)
                        .background(homeTeal, in: RoundedRectangle(cornerRadius: AppTheme.corner(28, in: "home"), style: .continuous))
                    }
                    .buttonStyle(FiladelfiaHomeButtonStyle())
                    HStack(spacing: 10) {
                        Image(systemName: "iphone").font(.system(size: 19, weight: .bold)).foregroundStyle(AppTheme.accent(in: "home"))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("iOS \(AppInfo.osVersion)").font(.subheadline.weight(.bold)).foregroundStyle(AppTheme.text(in: "home"))
                            Text(AppInfo.displayMachineName).font(.caption).foregroundStyle(AppTheme.muted(in: "home"))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 78)
                    .appCard(28)
                }
            }
            .padding(.horizontal, 18)
        }
    }

    private var licenseTime: (value: String, unit: String) {
        ("Activo", "")
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.title2.weight(.heavy)).monospacedDigit().foregroundStyle(AppTheme.text(in: "home"))
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(AppTheme.muted(in: "home"))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Functions

    private var functions: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(AppDesign.text("home.installed", "Tus funciones"))
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(AppTheme.text(in: "home"))
                Spacer()
                Button { openScreen("functions") } label: {
                    Text("Ver todas")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 16)
                        .frame(height: 44)
                        .background(homeTeal, in: Capsule())
                }
                .buttonStyle(FiladelfiaHomeButtonStyle())
            }
            .padding(.horizontal, 18)
            if patchStore.items.isEmpty {
                Text(AppDesign.text("home.empty", "Sin funciones instaladas"))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.muted(in: "home"))
                    .frame(maxWidth: .infinity, minHeight: 110)
                    .appCard(24)
                    .padding(.horizontal, 18)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(patchStore.items.prefix(8)) { item in
                            let name = item.packageURL.deletingPathExtension().lastPathComponent
                            Button { openScreen("functions") } label: {
                                FunctionPoster(
                                    name: name, detail: "Free Fire", icon: FunctionPoster.symbol(for: name),
                                    isOn: DevicePatchService.latestReceipt(projectID: item.id) != nil, isLocked: item.isLocked
                                )
                                .frame(width: 168)
                            }
                            .buttonStyle(FiladelfiaHomeButtonStyle())
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 6)
                }
            }
        }
    }

}

private struct WelcomeBannerCard: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            VStack(spacing: 0) {
                Image("FiladelfiaBanner")
                    .resizable().scaledToFill().frame(height: 92).clipped()
                Rectangle().fill(LinearGradient(colors: [Color.black.opacity(0.95), Color(red: 0.02, green: 0.18, blue: 0.16).opacity(0.82)], startPoint: .top, endPoint: .bottom))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("DARK RESET STORE")
                    .font(.caption.weight(.heavy)).tracking(1.0).foregroundStyle(.white)
                Text("Bienvenido al centro de control")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Key activa · Servidor estable")
                    .font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.86))
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            Label("Toca para ver el tutorial", systemImage: "play.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(.black.opacity(0.48)))
                .overlay(Capsule().stroke(.white.opacity(0.22), lineWidth: 1))
                .padding(10)
        }
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.22), lineWidth: 1))
        .shadow(color: Color(red: 0.06, green: 0.85, blue: 0.64).opacity(0.18), radius: 18, y: 8)
    }
}

private struct ActivationTutorialPortal: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("ACTIVATION PORTAL")
                        .font(.caption.weight(.heavy)).tracking(1.4)
                        .foregroundStyle(.white.opacity(0.58))
                    Text("Tutorial de activación")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(.white)
                    Text("By Jeefy")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.64))

                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color.white.opacity(0.045))
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(.white.opacity(0.24), lineWidth: 1)
                        VStack(spacing: 10) {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(.white.opacity(0.90))
                            Text("VIDEO DE ACTIVACIÓN")
                                .font(.caption.weight(.heavy))
                                .tracking(1.1)
                                .foregroundStyle(.white.opacity(0.72))
                            Text("Próximamente")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.45))
                        }
                    }
                    .frame(height: 190)
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(.white.opacity(0.08), lineWidth: 6)
                            .blur(radius: 8)
                    }

                    TutorialStep(number: "01", title: "Obtén tu Key", detail: "Usa una Key válida de DARK RESET para comenzar.")
                    TutorialStep(number: "02", title: "Activa tu acceso", detail: "Escribe la Key en la pantalla de acceso y pulsa Entrar.")
                    TutorialStep(number: "03", title: "Configura tu panel", detail: "En Home puedes activar o desactivar los módulos disponibles.")
                    TutorialStep(number: "04", title: "Disfruta DARK RESET", detail: "Revisa Visual, Skin e Info desde la barra inferior.")
                }
                .padding(22)
            }
        }
    }
}

private struct TutorialStep: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number)
                .font(.caption.weight(.heavy))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.white.opacity(0.14)))
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline.weight(.bold)).foregroundStyle(.white)
                Text(detail).font(.subheadline).foregroundStyle(.white.opacity(0.62))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { DarkCrystalSurface(radius: 20, selected: false) }
    }
}

private struct AquaFlowBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFlowing = false

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height

            ZStack {
                Color.black

                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                .white.opacity(0.25),
                                Color(red: 0.56, green: 0.94, blue: 0.88).opacity(0.20),
                                .clear
                            ],
                            center: .center,
                            startRadius: 4,
                            endRadius: width * 0.48
                        )
                    )
                    .frame(width: width * 1.02, height: height * 0.48)
                    .blur(radius: 42)
                    .scaleEffect(isFlowing ? 1.08 : 0.92)
                    .offset(
                        x: isFlowing ? width * 0.12 : -width * 0.12,
                        y: isFlowing ? -height * 0.18 : -height * 0.08
                    )

                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                .white.opacity(0.14),
                                Color(red: 0.60, green: 0.91, blue: 0.88).opacity(0.10),
                                .clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: width * 0.32
                        )
                    )
                    .frame(width: width * 0.46, height: height * 0.58)
                    .blur(radius: 34)
                    .rotationEffect(.degrees(isFlowing ? 18 : -14))
                    .offset(
                        x: isFlowing ? -width * 0.22 : width * 0.22,
                        y: isFlowing ? height * 0.08 : -height * 0.04
                    )
            }
            .frame(width: width, height: height)
            .clipped()
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) {
                    isFlowing = true
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct HomeModuleAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct HomeSelectionNotice: Identifiable {
    let id = UUID()
    let title: String
    let selected: Bool
}

/// Native Liquid Glass feedback for the Home module selector.
private struct HomeSelectionGlassNotice: View {
    let notice: HomeSelectionNotice
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var reflectionProgress: CGFloat = -0.5

    private let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: notice.selected ? "checkmark" : "minus")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white.opacity(notice.selected ? 1 : 0.75))
                .frame(width: 40, height: 40)
                .background {
                    Circle()
                        .fill(LinearGradient(
                            colors: [.white.opacity(notice.selected ? 0.20 : 0.11), .white.opacity(0.035)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .overlay(Circle().strokeBorder(.white.opacity(0.23), lineWidth: 0.75))
                }
                .contentTransition(.opacity)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(notice.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text(notice.selected ? "Seleccionado" : "Deseleccionado")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.68))
            }
            .contentTransition(.opacity)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .modifier(HomeNoticeGlassMaterial())
        .overlay {
            if !reduceMotion && !reduceTransparency {
                GeometryReader { area in
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.16), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: area.size.width * 0.35, height: area.size.height * 2)
                    .rotationEffect(.degrees(20))
                    .offset(x: area.size.width * reflectionProgress, y: -area.size.height / 2)
                }
                .clipShape(shape)
                .accessibilityHidden(true)
            }
        }
        .overlay {
            shape.strokeBorder(LinearGradient(
                colors: [.white.opacity(0.42), .white.opacity(0.06), .white.opacity(0.23)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ), lineWidth: 0.75)
        }
        .shadow(color: .black.opacity(0.38), radius: 18, y: 8)
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: notice.id)
        .task(id: notice.id) {
            guard !reduceMotion && !reduceTransparency else { return }
            var reset = Transaction(animation: nil)
            reset.disablesAnimations = true
            withTransaction(reset) { reflectionProgress = -0.5 }
            try? await Task.sleep(nanoseconds: 40_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.72)) { reflectionProgress = 1.4 }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(notice.title), \(notice.selected ? "Seleccionado" : "Deseleccionado")")
    }
}

private struct HomeNoticeGlassMaterial: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background { DarkCrystalSurface(radius: 24, selected: true) }
        } else {
            content.glassEffect(
                .regular.tint(.black.opacity(0.50)),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
        }
    }
}
