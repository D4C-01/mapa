import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("app.colorScheme") private var colorSchemeKey = "system"
    @AppStorage(FeatureVisibility.cleanerStorageKey) private var cleanerEnabled = true
    @AppStorage("sandboxForceKernel") private var forceKernel = false
    @AppStorage("sandboxForceQuery") private var forceQuery = false

    @State private var showLogs = false

    private var isList: Bool { AppDesign.layout("settings") == "list" }
    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 12), count: isList ? 1 : 2) }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    AppHeadline(title: AppDesign.text("settings.nav", "Perfil")) {
                        AppRoundButton(icon: "xmark", label: "Cerrar") { dismiss() }
                    }
                    if AppDesign.colorScheme == nil { appearance }
                    controls
                    device
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 40)
            }
            .background { AppCanvas() }
            .toolbar(.hidden, for: .navigationBar)
        }
        .environment(\.appScreen, "settings")
        .tint(AppTheme.accent(in: "settings"))
        .sheet(isPresented: $showLogs) { LogView() }
    }

    // MARK: - Controls

    private var appearance: some View {
        HStack(spacing: 6) {
            ForEach([("light", "Claro", "sun.max.fill"), ("dark", "Oscuro", "moon.fill"), ("system", "Auto", "circle.lefthalf.filled")], id: \.0) { value, title, icon in
                let selected = colorSchemeKey == value
                Button { colorSchemeKey = value } label: {
                    Label(title, systemImage: icon)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(selected ? AppTheme.onFill(in: "settings") : AppTheme.muted(in: "settings"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(selected ? AppTheme.fill(in: "settings") : .clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(5)
        .appCard(28)
    }

    private var controls: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            toggleTile("sparkles", "Limpiador", "Limpia al salir del juego", isOn: $cleanerEnabled)
            toggleTile("memorychip.fill", "Forzar kernel", "iOS 17 a 26.0", isOn: probing($forceKernel))
            if AppInfo.versionTuple.major == 26 {
                toggleTile("wand.and.stars", "Forzar bad_query", "Solo iOS 26.6.2", isOn: probing($forceQuery))
            }
            NavigationLink { SandboxDiagnosticsView().toolbar(.visible, for: .navigationBar) } label: {
                tile("stethoscope", "Diagnóstico", "Permisos de la app", isOn: false)
            }
            .buttonStyle(.plain)
            Button { showLogs = true } label: { tile("terminal.fill", "Registro", "Qué hizo la app", isOn: false) }
                .buttonStyle(.plain)
        }
    }

    /// These switches change how access is probed, so the last result no longer counts.
    private func probing(_ value: Binding<Bool>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue }, set: { value.wrappedValue = $0; SandboxAccess.invalidateProbeCache() })
    }

    private func toggleTile(_ icon: String, _ title: String, _ detail: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: { tile(icon, title, detail, isOn: isOn.wrappedValue) }
            .buttonStyle(.plain)
            .accessibilityValue(isOn.wrappedValue ? "Activado" : "Desactivado")
    }

    private func tile(_ icon: String, _ title: String, _ detail: String, isOn: Bool) -> some View {
        let ink = isOn ? AppTheme.onFill(in: "settings") : AppTheme.text(in: "settings")
        let shape = RoundedRectangle(cornerRadius: AppTheme.corner(26, in: "settings"), style: .continuous)
        let layout = isList ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        return layout {
            Image(systemName: icon).font(.system(size: 22, weight: .bold))
                .foregroundStyle(isOn ? ink : AppTheme.accent(in: "settings"))
                .frame(width: isList ? 30 : nil)
            if !isList { Spacer(minLength: 16) }
            Text(title).font(.subheadline.weight(.heavy)).foregroundStyle(ink)
            if isList { Spacer(minLength: 0) }
            Text(detail).font(.caption).foregroundStyle(isOn ? ink.opacity(0.8) : AppTheme.muted(in: "settings"))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: isList ? 60 : 122)
        .background { if isOn { shape.fill(AppTheme.fill(in: "settings")) } else { Color.clear.appCard(26) } }
        .contentShape(shape)
    }

    private var device: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(AppInfo.displayMachineName) · iOS \(AppInfo.osVersion) (\(AppInfo.osBuild))")
            Text("Motor: \(SandboxAccess.backend.displayName)")
            if let credit = AppDesign.current.characterCredit { Text("Personaje 3D: \(credit)") }
        }
        .font(.caption)
        .foregroundStyle(AppTheme.muted(in: "settings"))
        .frame(maxWidth: .infinity, alignment: .center)
        .multilineTextAlignment(.center)
    }
}
