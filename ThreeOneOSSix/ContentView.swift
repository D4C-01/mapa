import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @EnvironmentObject private var patchDraftCoordinator: PatchDraftCoordinator
    @EnvironmentObject private var patchStore: PatchProjectStore
    @EnvironmentObject private var repositoryStore: PackageRepositoryStore
    @State private var tabNavigation: AppTabNavigationState
    // Brings the same tab back when iOS unloads the app in the background.
    @SceneStorage("selectedTab") private var lastTab = -1
    @State private var showSettings = false
    @State private var showLogs = false
    @State private var showAppGroupAlert = false
    @State private var showUnlockSheet = false
    @StateObject private var scanCoordinator = ScanCoordinator()
    @EnvironmentObject private var appState: AppState

    init() {
        AppDesign.applyToNavigationBar()
#if targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        let initialTab: Int
        if arguments.contains("--simulate-new-tab")
            || arguments.contains("--simulate-sources-tab")
            || arguments.contains("--simulate-installed-tab")
            || arguments.contains("--simulate-patch-tab")
            || arguments.contains("--simulate-features-tab") {
            initialTab = 0
        } else if arguments.contains("--simulate-files-tab") {
            initialTab = 4
        } else if arguments.contains("--simulate-search-tab") {
            initialTab = 5
        } else if arguments.contains("--simulate-cleaner-tab") {
            initialTab = 6
        } else if arguments.contains("--simulate-wallpaper-tab") {
            initialTab = 7
        } else {
            initialTab = 0
        }
        _tabNavigation = State(initialValue: AppTabNavigationState(selectedTab: initialTab))
        _showSettings = State(
            initialValue: arguments.contains("--simulate-settings")
        )
#else
        _tabNavigation = State(initialValue: AppTabNavigationState())
#endif
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularLayout
            } else {
                compactLayout
            }
        }
        .tint(AppTheme.accent)
        .appDesign()
        .imageScale(.small)
        .onChange(of: patchDraftCoordinator.request?.id) { requestID in
            if requestID != nil { tabNavigation.select(AppSection.installed.rawValue) }
        }
        .onChange(of: patchDraftCoordinator.importRequest?.id) { requestID in
            if requestID != nil { tabNavigation.select(AppSection.installed.rawValue) }
        }
        .onAppear {
            if visibleTabs.contains(where: { $0.rawValue == lastTab }) {
                tabNavigation.select(lastTab)
            } else if AppDesign.current.tabs != nil, let first = visibleTabs.first {
                tabNavigation.select(first.rawValue)
            }
            tabNavigation.reconcileSelection(with: featureVisibility)
#if !targetEnvironment(simulator)
            if SandboxAccess.needsWorseQuery, SandboxAccess.appGroup == nil {
                showAppGroupAlert = true
            }
#endif
        }
        .onChange(of: tabNavigation.selectedTab) { lastTab = $0 }
        .alert(language.text("appgroup.title"), isPresented: $showAppGroupAlert) {
            Button(language.text("common.ok")) {}
        } message: {
            Text(language.text("appgroup.message"))
        }
        .environmentObject(scanCoordinator)
        .sheet(isPresented: $showSettings) { SettingsView().appDesign(in: "settings") }
        .sheet(isPresented: $showLogs) { LogView() }
        .sheet(isPresented: $scanCoordinator.isPresented) {
            ScanProgressSheet()
                .environmentObject(scanCoordinator)
                .environment(\.appLanguage, language)
        }
        .overlay(alignment: .bottom) {
            if scanCoordinator.isRunning && !scanCoordinator.isPresented {
                ScanRunningBanner()
                    .environmentObject(scanCoordinator)
                    .environment(\.appLanguage, language)
            }
        }
        .overlay(alignment: .top) {
            // Kernel devices need a ran-once-per-launch unlock. The banner is
            // top-aligned so it reads before any list content, and only shows
            // while the chain has not succeeded — a settled failure stays
            // visible through the Unlock screen rather than nagging here.
            if appState.needsUnlock {
                // A NavigationLink here did nothing: this overlay lives
                // outside the TabView / NavigationSplitView, so there is no
                // navigation container to push into. The banner looked
                // tappable and swallowed every tap (3.2.7–3.2.8-34 beta).
                Button {
                    showUnlockSheet = true
                } label: {
                    UnlockBanner()
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }
        }
        .sheet(isPresented: $showUnlockSheet) {
            NavigationStack {
                UnlockView()
            }
        }
        .patchStorePresentation(patchStore)
        .repositoryStorePresentation(repositoryStore, patchStore: patchStore)
    }

    private var compactLayout: some View {
        let bar = AppTabBar(
            items: visibleTabs.map { .init(id: $0.rawValue, screen: $0.designID ?? "", title: title(of: $0), icon: icon(of: $0)) },
            selection: tabSelection
        )
        return TabView(selection: tabSelection) {
            ForEach(visibleTabs) { section in
                sectionContent(section)
                    .toolbar(.hidden, for: .tabBar)
                    .tag(section.rawValue)
            }
        }
        .overlay(alignment: AppTabBar.style == .rail ? .leading : .bottom) { bar.ignoresSafeArea(.keyboard) }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private var regularLayout: some View {
        NavigationSplitView {
            List {
                ForEach(visibleTabs) { section in
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            tabNavigation.select(section.rawValue)
                        }
                    } label: {
                        Label(title(of: section), systemImage: icon(of: section))
                            .fontWeight(section.rawValue == tabNavigation.selectedTab ? .semibold : .regular)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(
                        section.rawValue == tabNavigation.selectedTab
                            ? AppTheme.accent.opacity(0.14)
                            : Color.clear
                    )
                    .accessibilityAddTraits(
                        section.rawValue == tabNavigation.selectedTab ? .isSelected : []
                    )
                }
            }
            .navigationTitle(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "DARK RESET")
            .navigationSplitViewColumnWidth(min: 210, ideal: 240, max: 300)
        } detail: {
            sectionContent(selectedVisibleSection)
                .id(selectedVisibleSection.rawValue)
        }
        .navigationSplitViewStyle(.balanced)
    }

    private func sectionContent(_ section: AppSection) -> some View {
        let screen = section.designID ?? ""
        return sectionView(section)
            .appDesign(in: screen)
            .tint(AppTheme.accent(in: screen))
            .environment(\.appScreen, screen)
            .environment(\.openScreen) { name in
                if let section = visibleTabs.first(where: { $0.designID == name }) { tabNavigation.select(section.rawValue) }
            }
    }

    @ViewBuilder
    private func sectionView(_ section: AppSection) -> some View {
        switch section {
        case .home:
            FiladelfiaHomeView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .new:
            RepositoryNewView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .sources:
            // Pestaña "Visual" del diseño del cliente (vídeo): módulos visuales con toggle reversible.
            VisualModulesView(onOpenSettings: openSettings)
        case .installed:
            // Pestaña "Info" del diseño del cliente (vídeo): about / build / estado de licencia.
            InfoAboutView(onOpenSettings: openSettings)
        case .files:
            AppDataBrowserView(
                tabSession: filesTabSession,
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .search:
            RepositorySearchView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .cleaner:
            CleanerView(onOpenSettings: openSettings)
        case .backup:
            BackupTabView()
        case .wallpapers:
            // Pestaña "Ajustes" del diseño del cliente (vídeo): tarjetas de estado.
            AjustesStatusView(onOpenSettings: openSettings)
        }
    }

    private var visibleTabs: [AppSection] {
        AppDesign.arrange(featureVisibility.visibleSections, id: \.designID)
    }

    private func title(of section: AppSection) -> String {
        guard let title = AppDesign.tab(section.designID)?.title, !title.isEmpty else {
            return language.text(section.titleKey)
        }
        return title
    }

    private func icon(of section: AppSection) -> String {
        guard let icon = AppDesign.tab(section.designID)?.icon, UIImage(systemName: icon) != nil else {
            return section.systemImage
        }
        return icon
    }

    private var tabSelection: Binding<Int> {
        Binding(
            get: { tabNavigation.selectedTab },
            set: { tabNavigation.select($0) }
        )
    }

    private var filesTabSession: Binding<FilesTabSession> {
        Binding(
            get: { tabNavigation.filesTabs },
            set: { tabNavigation.setFilesTabs($0) }
        )
    }

    private var featureVisibility: FeatureVisibility {
        FeatureVisibility(
            selectedSections: [.home, .sources, .wallpapers, .installed],
            wallpapersSupported: WallpaperFeatureSupportPolicy.isSupported(
                major: AppInfo.versionTuple.major
            ),
            developerModeEnabled: true
        )
    }

    private var selectedVisibleSection: AppSection {
        let selected = AppSection(rawValue: tabNavigation.selectedTab)
        return selected.flatMap {
            featureVisibility.isVisible($0) ? $0 : nil
        } ?? .home
    }

    private func openSettings() {
        showSettings = true
    }

    private func openLogs() {
        showLogs = true
    }
}

private extension AppSection {
    /// How design.json calls this tab.
    var designID: String? {
        switch self {
        case .home: return "home"
        case .sources: return "social"
        case .wallpapers: return "skins"
        case .installed: return "functions"
        default: return nil
        }
    }
}

// MARK: - Pestañas del diseño del cliente (vídeo): Visual / Ajustes / Info
// Son las pantallas tal como salen en el vídeo del cliente. El prototipo del
// vídeo las muestra como pantallas propias; aquí reemplazan a Redes/Skins/
// Funciones en esas tres tabs. La lógica real de la 3106 sigue en el proyecto.

/// Cabecera de marca compartida por las pestañas secundarias.
private struct BrandTabHeader: View {
    let onProfile: () -> Void
    @Environment(\.appScreen) private var screen

    var body: some View {
        HStack(spacing: 12) {
            DarkResetParticleLogo(size: 44)
            Text(AppTheme.appName)
                .font(.title2.weight(.heavy))
                .foregroundStyle(AppTheme.text(in: screen))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 6)
            AppRoundButton(icon: "person.fill", label: "Perfil y ajustes", action: onProfile)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }
}

/// Fila-interruptor reversible: tocar activa, volver a tocar regresa al original.
private struct FeatureToggleRow: View {
    let title: String
    let subtitle: String
    var thumbnail: String? = nil
    @Binding var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 14) {
                if let thumbnail {
                    Image(thumbnail)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(red: 0.08, green: 0.42, blue: 1.0).opacity(isOn ? 0.95 : 0), lineWidth: 2)
                        }
                        .shadow(color: Color(red: 0.08, green: 0.42, blue: 1.0).opacity(isOn ? 0.95 : 0), radius: isOn ? 18 : 0)
                        .scaleEffect(isOn ? 1.04 : 1.0)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(Color(white: 0.64))
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                DarkCrystalSwitch(isOn: isOn)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
            .background { DarkCrystalSurface(radius: 22, selected: isOn) }
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(CrystalPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(isOn ? "Activado" : "Desactivado")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

/// Tarjeta de estado (solo lectura): título + detalle.
private struct StatusCard: View {
    let title: String
    let detail: String
    @Environment(\.appScreen) private var screen

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(AppTheme.text(in: screen))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted(in: screen))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(20)
    }
}

/// Pestaña "Visual": módulos visuales con interruptor reversible (FOV / Crosshair / Bordes).
struct VisualModulesView: View {
    let onOpenSettings: () -> Void
    @State private var fov = false
    @State private var crosshair = false
    @State private var edges = false

    var body: some View {
        GeometryReader { geometry in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    BrandTabHeader(onProfile: onOpenSettings)
                        .padding(.bottom, 15)
                    sectionTitle("PORTADA VISUAL")
                        .padding(.bottom, 12)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            cover("WeaponCoverOne", label: "Megalodón Alfa", width: geometry.size.width * 0.39)
                            cover("WeaponCoverTwo", label: "Diseño rojo y blanco", width: geometry.size.width * 0.39)
                            cover("WeaponCoverThree", label: "Diseño Halloween", width: geometry.size.width * 0.39)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 4)
                    }
                    .padding(.bottom, 20)
                    sectionTitle("MÓDULOS VISUALES")
                        .padding(.bottom, 12)
                    VStack(spacing: 12) {
                        FeatureToggleRow(title: "Indicador de Campo (FOV)", subtitle: "Amplía la visión alrededor del jugador.", thumbnail: "WeaponCoverOne", isOn: $fov)
                        FeatureToggleRow(title: "Mira Central (Crosshair)", subtitle: "Muestra una referencia visual en el centro.", thumbnail: "WeaponCoverTwo", isOn: $crosshair)
                        FeatureToggleRow(title: "Resaltado de Bordes", subtitle: "Marca visualmente los contornos importantes.", thumbnail: "WeaponCoverThree", isOn: $edges)
                    }
                    .padding(.horizontal, 18)
                    Spacer(minLength: 24)
                }
            }
        }
        .appBarSpace()
        .background {
            AppCanvas()
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .heavy))
            .tracking(1.8)
            .foregroundStyle(Color(white: 0.60))
            .padding(.horizontal, 20)
    }

    private func cover(_ asset: String, label: String, width: CGFloat) -> some View {
        Image(asset)
            .resizable()
            .scaledToFill()
            .frame(width: max(136, width), height: 94)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(.white.opacity(0.20), lineWidth: 1)
            }
            .accessibilityLabel(label)
    }
}

/// Pestaña "Ajustes": tarjetas de estado (Respuesta Táctil / Fondo Ambiental / Estado de Licencia).
struct AjustesStatusView: View {
    let onOpenSettings: () -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                BrandTabHeader(onProfile: onOpenSettings)
                Text("SKIN")
                    .font(.caption.weight(.heavy)).tracking(1.2)
                    .foregroundStyle(AppTheme.muted(in: "skins"))
                    .padding(.horizontal, 20).padding(.top, 6)
                InfoGlassCard {
                    HStack(spacing: 14) {
                        Image(systemName: "sparkles")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color(red: 0.12, green: 0.55, blue: 1.0))
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color.blue.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 5) {
                            Text("PRÓXIMAMENTE")
                                .font(.caption.weight(.heavy)).tracking(1.1)
                                .foregroundStyle(Color(red: 0.12, green: 0.55, blue: 1.0))
                            Text("Nuevas skins disponibles próximamente.")
                                .font(.headline.weight(.bold)).foregroundStyle(.white)
                            Text("Mensaje de CyberTeam")
                                .font(.caption).foregroundStyle(.white.opacity(0.58))
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.bottom, 28)
        }
        .appBarSpace()
        .background { AppCanvas() }
    }
}

/// Pestaña "Info": about del prototipo (UI / Versión de Build / Estado de Licencia).
struct InfoAboutView: View {
    let onOpenSettings: () -> Void
    @State private var selectedDeveloper: DeveloperProfile?
    @State private var keyOnlinePulse = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                BrandTabHeader(onProfile: onOpenSettings)
                Text("INFO")
                    .font(.caption.weight(.heavy)).tracking(1.2)
                    .foregroundStyle(AppTheme.muted(in: "functions"))
                    .padding(.horizontal, 20).padding(.top, 6)
                InfoGlassCard {
                    HStack(alignment: .center, spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.10))
                                .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))
                            Image(systemName: "key.fill")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("ESTADO DE KEY")
                                .font(.caption.weight(.heavy)).tracking(1.1)
                                .foregroundStyle(.white.opacity(0.62))
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 8, height: 8)
                                    .shadow(color: .green.opacity(keyOnlinePulse ? 0.95 : 0.35), radius: keyOnlinePulse ? 8 : 3)
                                    .scaleEffect(keyOnlinePulse ? 1.18 : 0.82)
                                Text("Key activa")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                            Text("Acceso verificado correctamente")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.62))
                        }
                        Spacer()
                        Text("30 días")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 8)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }
                }
                .padding(.horizontal, 18)

                InfoGlassCard {
                    VStack(spacing: 0) {
                        InfoStatusRow(title: "Días restantes", value: "30 días", icon: "calendar")
                        InfoStatusRow(title: "Estado del servidor", value: "Online", icon: "server.rack", valueColor: .white)
                        InfoStatusRow(title: "Key vendida por", value: "DARK RESET", icon: "cart.fill")
                        InfoStatusRow(title: "Fecha de compra", value: "29 dic 2026", icon: "clock.fill")
                    }
                }
                .padding(.horizontal, 18)

                Text("DEVELOPERS")
                    .font(.caption.weight(.heavy)).tracking(1.2)
                    .foregroundStyle(AppTheme.muted(in: "functions"))
                    .padding(.horizontal, 20).padding(.top, 8)

                InfoGlassCard {
                    HStack(spacing: 12) {
                        DeveloperBadge(profile: DeveloperProfile(name: "Jeefy", role: "Developer")) { selectedDeveloper = $0 }
                        DeveloperBadge(profile: DeveloperProfile(name: "Nico", role: "Developer principal"), isPrincipal: true) { selectedDeveloper = $0 }
                    }
                }
                .padding(.horizontal, 18)

                Text("PROMOTORES")
                    .font(.caption.weight(.heavy)).tracking(1.2)
                    .foregroundStyle(AppTheme.muted(in: "functions"))
                    .padding(.horizontal, 20).padding(.top, 8)

                InfoGlassCard {
                    VStack(spacing: 0) {
                        PromoterRow(title: "Promotor principal", name: "Blast")
                        Divider().overlay(Color.white.opacity(0.10))
                        PromoterRow(title: "Promotor asociado", name: "Sin asignar")
                    }
                }
                .padding(.horizontal, 18)
            }
            .padding(.bottom, 28)
        }
        .appBarSpace()
        .background { AppCanvas() }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                keyOnlinePulse = true
            }
        }
        .sheet(item: $selectedDeveloper) { developer in
            DeveloperDetailCard(profile: developer)
                .presentationDetents([.height(330)])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }
}

private struct DeveloperProfile: Identifiable {
    let id = UUID()
    let name: String
    let role: String
}

private struct InfoGlassCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(16)
            .background {
                DarkCrystalSurface(radius: 22, selected: false)
            }
    }
}

private struct InfoStatusRow: View {
    let title: String
    let value: String
    let icon: String
    var valueColor: Color = .white

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
                .frame(width: 22)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.64))
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(valueColor)
        }
        .padding(.vertical, 10)
    }
}

private struct DeveloperBadge: View {
    let profile: DeveloperProfile
    var isPrincipal = false
    let onSelect: (DeveloperProfile) -> Void

    var body: some View {
        Button {
            onSelect(profile)
        } label: {
            VStack(spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(Color.white.opacity(0.14))
                        .overlay(Image(systemName: "person.fill").font(.caption).foregroundStyle(.white))
                        .frame(width: 38, height: 38)
                    if isPrincipal {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.yellow)
                            .shadow(color: .yellow.opacity(0.75), radius: 4)
                            .offset(x: 4, y: -5)
                    }
                }
                Text(profile.name).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                Text(profile.role).font(.caption2).foregroundStyle(.white.opacity(0.58))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(CrystalPressStyle())
    }
}

private struct DeveloperDetailCard: View {
    let profile: DeveloperProfile
    @State private var premiumFlash = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Circle()
                        .fill(Color.white.opacity(0.14))
                        .overlay(Image(systemName: "person.fill").foregroundStyle(.white))
                        .frame(width: 58, height: 58)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(profile.name).font(.title2.weight(.bold)).foregroundStyle(.white)
                        Text(profile.role).font(.subheadline).foregroundStyle(.white.opacity(0.58))
                    }
                }
                InfoSocialRow(icon: "play.rectangle.fill", title: "TikTok", value: "Próximamente")
                InfoSocialRow(icon: "chevron.left.forwardslash.chevron.right", title: "GitHub", value: "Próximamente")
                InfoSocialRow(icon: "link", title: "Red social", value: "Próximamente")
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                DarkCrystalSurface(radius: 26, selected: true)
                    .overlay {
                        GeometryReader { geometry in
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.42), .clear],
                                startPoint: .top, endPoint: .bottom
                            )
                            .frame(width: geometry.size.width * 0.20, height: geometry.size.height * 1.8)
                            .rotationEffect(.degrees(24))
                            .offset(x: premiumFlash ? geometry.size.width * 1.35 : -geometry.size.width * 1.35)
                            .opacity(premiumFlash ? 0 : 0.85)
                            .blendMode(.screen)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    }
            }
            .padding(18)
            .onAppear {
                premiumFlash = false
                withAnimation(.easeInOut(duration: 0.75)) {
                    premiumFlash = true
                }
            }
        }
    }
}

private struct InfoSocialRow: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(.white.opacity(0.8)).frame(width: 24)
            Text(title).foregroundStyle(.white.opacity(0.65))
            Spacer()
            Text(value).foregroundStyle(.white).fontWeight(.semibold)
        }
    }
}

private struct PromoterRow: View {
    let title: String
    let name: String

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.white.opacity(0.12))
                .overlay {
                    Image(systemName: "megaphone.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(name)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.58))
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.35))
        }
        .padding(.vertical, 10)
    }
}
