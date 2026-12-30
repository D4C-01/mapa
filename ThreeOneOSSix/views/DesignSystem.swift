import SwiftUI
import UIKit
import WebKit
import SceneKit
import AudioToolbox

enum AppTheme {
    static let accent = AppDesign.color("accent") ?? Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1.00, green: 0.22, blue: 0.22, alpha: 1.00)
                : UIColor(red: 0.88, green: 0.10, blue: 0.10, alpha: 1.00)
        }
    )
    static let pageBackground = Color(uiColor: .systemBackground)
    static let consoleBackground = Color(uiColor: .secondarySystemBackground)
    static let pageInset: CGFloat = 16
    static let rowIconSize: CGFloat = 17
    static let rowIconFrame: CGFloat = 28
    static let fileRowIconSize: CGFloat = 17
    static let fileRowIconFrame: CGFloat = 30
    static let fileRowHeight: CGFloat = 60
    static let appIconSize: CGFloat = 32
    static let emptyIconSize: CGFloat = 30
    static let selectionIconSize: CGFloat = 18
    static let contentCardCornerRadius: CGFloat = 20
    static let contentCardInset: CGFloat = 16
    static let contentCardPadding: CGFloat = 16
}

struct AppCardBorder: View {
    var body: some View {
        RoundedRectangle(
            cornerRadius: AppTheme.contentCardCornerRadius,
            style: .continuous
        )
        .strokeBorder(
            Color(uiColor: .separator).opacity(0.22),
            lineWidth: 0.5
        )
        .accessibilityHidden(true)
    }
}

struct AppRowIcon: View {
    let systemName: String
    var tint: Color = AppTheme.accent
    var symbolSize: CGFloat = AppTheme.rowIconSize
    var frameSize: CGFloat = AppTheme.rowIconFrame

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(tint.opacity(0.12))
            Image(systemName: systemName)
                .font(.system(size: symbolSize, weight: .medium))
                .foregroundStyle(tint)
        }
        .frame(width: frameSize, height: frameSize)
        .accessibilityHidden(true)
    }
}

struct AppSearchField: View {
    @Binding var text: String
    let prompt: String
    let clearLabel: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField(prompt, text: $text)
                .font(.body)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(clearLabel)
            }
        }
        .padding(.horizontal, 11)
        .frame(minHeight: 36)
        .background(
            Color(uiColor: .secondarySystemFill),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .padding(.horizontal, AppTheme.pageInset)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

struct AppLogo: View {
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let icon = UIImage(named: "AppIcon60x60")
                ?? Bundle.main.path(forResource: "AppIcon60x60@2x", ofType: "png").flatMap(UIImage.init(contentsOfFile:))
                ?? UIImage(named: "AppIcon") {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "slider.horizontal.3")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AppTheme.accent)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct DarkResetParticleLogo: View {
    var size: CGFloat = 44
    @State private var animate = false
    private let particles: [(CGFloat, CGFloat, CGFloat)] = [(-0.45, -0.42, 2.5), (0.42, -0.34, 3), (0.52, 0.08, 2), (-0.48, 0.30, 2), (0.34, 0.45, 1.8), (-0.20, -0.56, 1.6)]
    var body: some View {
        ZStack {
            Image("DarkResetLogo").resizable().scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
                .shadow(color: .blue.opacity(0.35), radius: 10)
            ForEach(Array(particles.enumerated()), id: \.offset) { index, particle in
                Circle().fill(Color(red: 0.12, green: 0.55, blue: 1.0))
                    .frame(width: particle.2, height: particle.2).shadow(color: .blue, radius: 4)
                    .offset(x: particle.0 * size + (animate ? CGFloat(index % 2 == 0 ? 7 : -6) : 0), y: particle.1 * size + (animate ? -12 : 5))
                    .opacity(animate ? 0.05 : 0.9)
                    .animation(.easeInOut(duration: 1.6 + Double(index) * 0.12).repeatForever(autoreverses: false).delay(Double(index) * 0.12), value: animate)
            }
        }.frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .onAppear { animate = true }.accessibilityHidden(true)
    }
}

// MARK: - Design chosen in the IPA builder

/// The look picked in the IPA builder, read from design.json inside the app.
struct AppDesign: Decodable {
    struct Tab: Decodable {
        let id: String
        var title: String?
        var icon: String?
        var hidden: Bool?
    }

    struct Background: Decodable {
        var style: String?
        var start: String?
        var end: String?
        var dim: Double?
    }

    /// One aim module shown on the Home screen as a reversible toggle.
    struct Module: Decodable, Identifiable {
        var name: String
        var detail: String?
        var icon: String?
        var id: String { name }
    }

    /// What one screen does differently from the rest of the app.
    struct Screen: Decodable {
        var layout: String?
        var accent: String?
        var background: Background?
        var colors: [String: String]?
        var cards: String?
        var radius: Double?
        var font: String?
        var buttons: String?
        /// A model of its own, or "none" for the logo.
        var character: String?
        var panel: String?
        var field: String?
    }

    var scheme: String?
    var colors: [String: String]?
    var background: Background?
    var radius: Double?
    var cards: String?
    var bar: String?
    var font: String?
    var buttons: String?
    var character: String?
    var characterCredit: String?
    var modules: [Module]?
    var tabs: [Tab]?
    var texts: [String: String]?
    var links: [String: String]?
    var hidden: [String]?
    var screens: [String: Screen]?

    static let current: AppDesign = {
        guard let url = Bundle.main.url(forResource: "design", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let design = try? JSONDecoder().decode(AppDesign.self, from: data) else { return standard }
        return design
    }()

    /// Used when the app was built without a design.
    private static let standard: AppDesign = {
        let json = ##"{"scheme":"dark","colors":{"background":"#0A0A0C","card":"#17171B","text":"#FAFAFA","muted":"#A3A3AD","accent":"#FF3B4E","button":"#FF3B4E","buttonText":"#FFFFFF","status":"#34D399","social":"#6D7BFF"},"background":{"style":"aurora","end":"#7A1022"},"cards":"glow","bar":"capsule","radius":22}"##
        return (try? JSONDecoder().decode(AppDesign.self, from: Data(json.utf8))) ?? AppDesign()
    }()

    /// The Sketchfab model on a screen's stage; nil shows the app's logo instead.
    static func character(in screen: String) -> String? {
        guard let id = current.screens?[screen]?.character ?? current.character else { return "local:bundle" }
        if id == "local:sukuna" || id == "local:bundle" { return id }
        guard id.count == 32, id.allSatisfy(\.isHexDigit) else { return nil }
        return id
    }

    /// Black or white, whichever reads better on the social color.
    static var onSocial: Color {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        guard let color = current.colors?["social"].flatMap(uiColor(hex:)) else { return .white }
        color.getRed(&red, green: &green, blue: &blue, alpha: nil)
        return 0.299 * red + 0.587 * green + 0.114 * blue > 0.6 ? .black : .white
    }

    private static var pictures: [String: UIImage] = [:]
    /// The picture of a screen ("design-bg-login.jpg") or of the whole app ("design-bg.jpg").
    static func picture(_ screen: String?) -> UIImage? {
        let name = screen.map { "design-bg-\($0)" } ?? "design-bg"
        if let known = pictures[name] { return known }
        let image = Bundle.main.path(forResource: name, ofType: "jpg").flatMap(UIImage.init(contentsOfFile:))
        pictures[name] = image
        return image
    }

    /// The aim modules the design asks the Home screen to show.
    static var homeModules: [Module] { current.modules ?? [] }

    static func text(_ id: String, _ original: String) -> String {
        guard let value = current.texts?[id], !value.isEmpty else { return original }
        return value
    }

    static func link(_ id: String) -> String {
        guard let value = current.links?[id], !value.isEmpty else { return "" }
        return value
    }

    static func linkLabel(_ id: String) -> String {
        link(id).replacingOccurrences(of: "^https?://", with: "", options: .regularExpression)
    }

    static func shows(_ id: String) -> Bool {
        !(current.hidden ?? []).contains(id)
    }

    /// The arrangement picked for a screen; empty means the original one.
    static func layout(_ screen: String) -> String {
        current.screens?[screen]?.layout ?? ""
    }

    static func color(_ id: String) -> Color? {
        current.colors?[id].flatMap(uiColor(hex:)).map(Color.init(uiColor:))
    }

    static func uiColor(hex: String) -> UIColor? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        return UIColor(
            red: CGFloat(value >> 16 & 0xFF) / 255,
            green: CGFloat(value >> 8 & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }

    static var colorScheme: ColorScheme? {
        switch current.scheme {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    static func fontDesign(in screen: String) -> Font.Design? {
        switch current.screens?[screen]?.font ?? current.font {
        case "system": return .default
        case "rounded": return .rounded
        case "serif": return .serif
        case "mono": return .monospaced
        default: return nil
        }
    }

    static func tab(_ id: String?) -> Tab? {
        current.tabs?.first { $0.id == id }
    }

    /// Puts the tabs in the chosen order and leaves out the hidden ones.
    static func arrange<Section>(_ sections: [Section], id: (Section) -> String?) -> [Section] {
        guard let tabs = current.tabs else { return sections }
        let order = Dictionary(tabs.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Home always leads, whatever the file says.
        func place(_ section: Section, _ offset: Int) -> Int {
            guard let id = id(section) else { return tabs.count + offset }
            return id == "home" ? -1 : order[id] ?? tabs.count + offset
        }
        return sections.enumerated()
            .filter { tab(id($0.element))?.hidden != true }
            .sorted { place($0.element, $0.offset) < place($1.element, $1.offset) }
            .map(\.element)
    }

    /// Navigation bar titles are drawn by UIKit, outside SwiftUI's styles.
    static func applyToNavigationBar() {
        var attributes: [NSAttributedString.Key: Any] = [:]
        if let color = current.colors?["text"].flatMap(uiColor(hex:)) { attributes[.foregroundColor] = color }
        let system: UIFontDescriptor.SystemDesign?
        switch current.font {
        case "rounded": system = .rounded
        case "serif": system = .serif
        case "mono": system = .monospaced
        default: system = nil
        }
        if let system {
            let base = UIFont.systemFont(ofSize: 17, weight: .semibold)
            if let descriptor = base.fontDescriptor.withDesign(system) {
                attributes[.font] = UIFont(descriptor: descriptor, size: 17)
            }
        }
        if !attributes.isEmpty { UINavigationBar.appearance().titleTextAttributes = attributes }
    }
}

extension AppTheme {
    static let canvas = AppDesign.color("background") ?? Color(uiColor: .systemGroupedBackground)
    static let card = AppDesign.color("card") ?? Color(uiColor: .secondarySystemGroupedBackground)
    static let button = AppDesign.color("button") ?? Color(uiColor: .label)
    static let buttonText = AppDesign.color("buttonText") ?? Color(uiColor: .systemBackground)
    static let status = AppDesign.color("status") ?? Color.green
    static let social = AppDesign.color("social") ?? Color(red: 0.35, green: 0.40, blue: 0.91)
    /// The accent of one screen, or the app's when it has none.
    static func accent(in screen: String) -> Color {
        AppDesign.current.screens?[screen]?.accent
            .flatMap(AppDesign.uiColor(hex:)).map(Color.init(uiColor:)) ?? accent
    }

    static let bar = AppDesign.color("bar") ?? card
    static var row: Color {
        switch AppDesign.current.cards {
        case "glass": return card.opacity(0.6)
        case "outline": return card.opacity(0.35)
        default: return card
        }
    }

    private static func own(_ id: String, in screen: String) -> Color? {
        AppDesign.current.screens?[screen]?.colors?[id].flatMap(AppDesign.uiColor(hex:)).map(Color.init(uiColor:))
    }
    static func text(in screen: String) -> Color { own("text", in: screen) ?? text }
    static func muted(in screen: String) -> Color { own("muted", in: screen) ?? muted }
    static func card(in screen: String) -> Color { own("card", in: screen) ?? card }
    static func cards(in screen: String) -> String { AppDesign.current.screens?[screen]?.cards ?? AppDesign.current.cards ?? "" }

    /// Scales every rounded corner with the slider in the builder.
    static func corner(_ original: CGFloat, in screen: String) -> CGFloat {
        guard let radius = AppDesign.current.screens?[screen]?.radius ?? AppDesign.current.radius else { return original }
        return original * CGFloat(radius) / contentCardCornerRadius
    }

    /// The big buttons: a capsule unless the design says otherwise.
    static func buttonShape(in screen: String) -> RoundedRectangle {
        switch AppDesign.current.screens?[screen]?.buttons ?? AppDesign.current.buttons {
        case "soft": return RoundedRectangle(cornerRadius: 16, style: .continuous)
        case "square": return RoundedRectangle(cornerRadius: 5, style: .continuous)
        default: return RoundedRectangle(cornerRadius: 100, style: .circular)
        }
    }
}

/// The background of every screen: a color, a gradient, lights, a grid or a picture.
struct AppCanvas: View {
    @Environment(\.appScreen) private var screen

    var body: some View {
        let own = AppDesign.current.screens?[screen]?.background
        let background = own ?? AppDesign.current.background
        let base = own?.start.flatMap(AppDesign.uiColor(hex:)).map(Color.init(uiColor:)) ?? AppTheme.canvas
        let accent = AppTheme.accent(in: screen)
        let end = background?.end.flatMap(AppDesign.uiColor(hex:)).map(Color.init(uiColor:)) ?? accent
        ZStack {
            base
            switch background?.style {
            case "gradient":
                LinearGradient(colors: [base, end], startPoint: .top, endPoint: .bottom)
            case "aurora":
                light(accent, 0.42, at: UnitPoint(x: 0.05, y: 0.02), radius: 380)
                light(end, 0.40, at: UnitPoint(x: 1.05, y: 0.36), radius: 360)
                light(accent, 0.26, at: UnitPoint(x: 0.1, y: 0.95), radius: 340)
            case "grid":
                grid
                light(accent, 0.34, at: UnitPoint(x: 0.5, y: -0.05), radius: 420)
                light(end, 0.22, at: UnitPoint(x: 0.5, y: 1.08), radius: 340)
            case "dots":
                dots
                light(end, 0.36, at: UnitPoint(x: 0.5, y: 1.05), radius: 420)
            case "stripes":
                stripes(end)
                light(accent, 0.30, at: UnitPoint(x: 0.9, y: 0), radius: 400)
            case "spot":
                light(end, 0.75, at: UnitPoint(x: 0.5, y: 0.30), radius: 460)
            case "image":
                if let image = AppDesign.picture(own == nil ? nil : screen) {
                    GeometryReader { area in
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: area.size.width, height: area.size.height)
                            .clipped()
                    }
                    base.opacity(min(max(background?.dim ?? 0.4, 0), 1))
                }
            default:
                EmptyView()
            }
            FluidBackdrop(accent: accent, secondary: end)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func light(_ color: Color, _ strength: Double, at center: UnitPoint, radius: CGFloat) -> some View {
        RadialGradient(
            colors: [color.opacity(strength), color.opacity(0)],
            center: center, startRadius: 0, endRadius: radius
        )
    }

    private var ink: Color { AppDesign.color("text").map { _ in AppTheme.text(in: screen) } ?? .gray }

    private var dots: some View {
        Canvas { context, size in
            var marks = Path()
            for x in stride(from: 12.0, through: size.width, by: 24) {
                for y in stride(from: 12.0, through: size.height, by: 24) {
                    marks.addEllipse(in: CGRect(x: x - 1.25, y: y - 1.25, width: 2.5, height: 2.5))
                }
            }
            context.fill(marks, with: .color(ink.opacity(0.15)))
        }
    }

    private func stripes(_ color: Color) -> some View {
        Canvas { context, size in
            var lines = Path()
            for x in stride(from: -size.height, through: size.width, by: 44) {
                lines.move(to: CGPoint(x: x, y: size.height))
                lines.addLine(to: CGPoint(x: x + size.height, y: 0))
            }
            context.stroke(lines, with: .color(color.opacity(0.20)), lineWidth: 14)
        }
    }

    private var grid: some View {
        Canvas { context, size in
            var lines = Path()
            for x in stride(from: 0, through: size.width, by: 32) {
                lines.move(to: CGPoint(x: x, y: 0))
                lines.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: 0, through: size.height, by: 32) {
                lines.move(to: CGPoint(x: 0, y: y))
                lines.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(lines, with: .color(ink.opacity(0.07)), lineWidth: 1)
        }
    }
}

private struct FluidBackdrop: View {
    let accent: Color
    let secondary: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flowing = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Capsule()
                    .fill(LinearGradient(colors: [accent.opacity(0.68), secondary.opacity(0.12)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: proxy.size.width * 1.75, height: proxy.size.height * 0.24)
                    .blur(radius: 62)
                    .rotationEffect(.degrees(flowing ? -20 : 14))
                    .scaleEffect(flowing ? 1.12 : 0.92)
                    .offset(x: flowing ? proxy.size.width * 0.48 : -proxy.size.width * 0.48, y: flowing ? -proxy.size.height * 0.10 : -proxy.size.height * 0.42)
                Capsule()
                    .fill(accent.opacity(0.42))
                    .frame(width: proxy.size.width * 1.55, height: proxy.size.height * 0.18)
                    .blur(radius: 52)
                    .rotationEffect(.degrees(flowing ? 18 : -14))
                    .scaleEffect(flowing ? 0.88 : 1.14)
                    .offset(x: flowing ? -proxy.size.width * 0.46 : proxy.size.width * 0.46, y: flowing ? proxy.size.height * 0.18 : proxy.size.height * 0.48)
                Capsule()
                    .fill(LinearGradient(colors: [accent.opacity(0.34), .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(width: proxy.size.width * 1.45, height: proxy.size.height * 0.16)
                    .blur(radius: 48)
                    .rotationEffect(.degrees(flowing ? -8 : 12))
                    .offset(x: flowing ? proxy.size.width * 0.22 : -proxy.size.width * 0.22, y: proxy.size.height * 0.46)
            }
            .blendMode(.screen)
            .allowsHitTesting(false)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) { flowing = true }
            }
        }
    }
}

private struct AppCardModifier: ViewModifier {
    @Environment(\.appScreen) private var screen
    let radius: CGFloat
    let border: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppTheme.corner(radius, in: screen), style: .continuous)
        content
            .background { surface(shape) }
            .overlay { edge(shape).accessibilityHidden(true) }
    }

    @ViewBuilder
    private func surface(_ shape: RoundedRectangle) -> some View {
        switch AppTheme.cards(in: screen) {
        case "glass":
            shape.fill(.ultraThinMaterial).overlay(shape.fill(AppTheme.card(in: screen).opacity(0.5)))
                .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
        case "glow":
            shape.fill(AppTheme.card(in: screen))
                .overlay(shape.fill(LinearGradient(
                    colors: [AppTheme.accent(in: screen).opacity(0.22), AppTheme.accent(in: screen).opacity(0)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )))
                .shadow(color: AppTheme.accent(in: screen).opacity(0.22), radius: 16, y: 6)
        case "outline":
            shape.fill(AppTheme.card(in: screen).opacity(0.35))
        default:
            shape.fill(AppTheme.card(in: screen))
        }
    }

    @ViewBuilder
    private func edge(_ shape: RoundedRectangle) -> some View {
        switch AppTheme.cards(in: screen) {
        case "glass":
            shape.strokeBorder(LinearGradient(
                colors: [.white.opacity(0.28), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom
            ), lineWidth: 1)
        case "glow":
            shape.strokeBorder(LinearGradient(
                colors: [AppTheme.accent(in: screen).opacity(0.75), AppTheme.accent(in: screen).opacity(0.10)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ), lineWidth: 1)
        case "outline":
            shape.strokeBorder(AppTheme.accent(in: screen).opacity(0.45), lineWidth: 1)
        default:
            if border { shape.strokeBorder(Color(uiColor: .separator).opacity(0.22), lineWidth: 0.5) }
        }
    }
}

/// The app's own navigation: an expanding capsule, a full bar or a rail on the side.
struct AppTabBar: View {
    struct Item: Identifiable {
        let id: Int
        let screen: String
        let title: String
        let icon: String
    }

    enum Style { case capsule, solid, rail }

    static let style: Style = {
        switch AppDesign.current.bar {
        case "solid": return .solid
        case "rail": return .rail
        default: return .capsule
        }
    }()
    static let height: CGFloat = 70
    static let railWidth: CGFloat = 66

    let items: [Item]
    @Binding var selection: Int
    @Namespace private var selectionNamespace

    private var screen: String { items.first { $0.id == selection }?.screen ?? "" }
    private var idle: Color { AppTheme.muted(in: screen) }

    var body: some View {
        Group {
            switch Self.style {
            case .capsule: capsule
            case .solid: solid
            case .rail: rail
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: selection)
    }

    private func button<Content: View>(_ item: Item, @ViewBuilder content: (Bool) -> Content) -> some View {
        let selected = item.id == selection
        return Button {
            selection = item.id
        } label: { content(selected).contentShape(Rectangle()) }
            .buttonStyle(CrystalPressStyle())
            .accessibilityLabel(item.title)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var capsule: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                button(item) { selected in
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 20, weight: .bold))
                        Text(item.title)
                            .font(.system(size: 11, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                    .foregroundStyle(selected ? Color.black : Color(white: 0.72))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background {
                        if selected {
                            Capsule()
                                .fill(LinearGradient(colors: [.white, Color(white: 0.90)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .overlay(Capsule().strokeBorder(.white.opacity(0.8), lineWidth: 1))
                                .shadow(color: .white.opacity(0.10), radius: 8, y: 2)
                                .matchedGeometryEffect(id: "selectedTab", in: selectionNamespace)
                        }
                    }
                }
            }
        }
        .padding(7)
        .background { pill }
        .frame(maxWidth: 480)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
        .overlay(alignment: .bottom) {
            Capsule()
                .fill(LinearGradient(colors: [.red.opacity(0.24), .clear], startPoint: .bottom, endPoint: .top))
                .frame(height: 12)
                .padding(.horizontal, 18)
                .allowsHitTesting(false)
        }
    }

    private var solid: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                button(item) { selected in
                    VStack(spacing: 5) {
                        Capsule().fill(selected ? AppTheme.accent(in: screen) : .clear).frame(width: 34, height: 4)
                        Spacer(minLength: 0)
                        Image(systemName: item.icon).font(.system(size: 20, weight: .bold))
                        Text(item.title).font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(selected ? AppTheme.accent(in: screen) : idle)
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.height)
                }
            }
        }
        .background { AppTheme.bar.ignoresSafeArea(edges: .bottom) }
    }

    private var rail: some View {
        VStack(spacing: 8) {
            ForEach(items) { item in
                button(item) { selected in
                    Image(systemName: item.icon)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(selected ? AppTheme.onFill(in: screen) : idle)
                        .frame(width: 50, height: selected ? 76 : 54)
                        .background { if selected { Capsule().fill(AppTheme.fill(in: screen)) } }
                }
            }
        }
        .padding(6)
        .background { pill }
        .padding(.leading, 10)
    }

    private var pill: some View {
        DarkCrystalSurface(radius: 100)
    }
}

private struct AppDesignModifier: ViewModifier {
    let screen: String

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.1, *) {
            colored(content).fontDesign(AppDesign.fontDesign(in: screen))
        } else {
            colored(content)
        }
    }

    /// System parts such as blurs follow a screen that has its own background.
    private var scheme: ColorScheme? {
        guard let hex = AppDesign.current.screens?[screen]?.background?.start, let color = AppDesign.uiColor(hex: hex) else { return nil }
        var white: CGFloat = 0
        color.getWhite(&white, alpha: nil)
        return white < 0.6 ? .dark : .light
    }

    @ViewBuilder
    private func colored(_ content: Content) -> some View {
        let own = AppDesign.current.screens?[screen]?.colors
        let isColored = ["text", "muted"].contains { AppDesign.current.colors?[$0] != nil || own?[$0] != nil }
        if isColored {
            content.foregroundStyle(AppTheme.text(in: screen), AppTheme.muted(in: screen)).transformEnvironment(\.colorScheme) { $0 = scheme ?? $0 }
        } else {
            content.transformEnvironment(\.colorScheme) { $0 = scheme ?? $0 }
        }
    }
}

private struct AppScreenKey: EnvironmentKey {
    static let defaultValue = ""
}

extension EnvironmentValues {
    /// How design.json calls the screen being drawn.
    var appScreen: String {
        get { self[AppScreenKey.self] }
        set { self[AppScreenKey.self] = newValue }
    }
}

extension View {
    func appCard(_ radius: CGFloat, border: Bool = true) -> some View {
        modifier(AppCardModifier(radius: radius, border: border))
    }

    /// Room at the end of a screen so the app's own tab bar never covers it.
    @ViewBuilder
    func appBarSpace() -> some View {
        if AppTabBar.style == .rail {
            safeAreaInset(edge: .leading, spacing: 0) { Color.clear.frame(width: AppTabBar.railWidth) }
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: AppTabBar.height + (AppTabBar.style == .capsule ? 14 : 0))
            }
        }
    }

    /// Text colors and typeface for everything inside.
    func appDesign(in screen: String = "") -> some View { modifier(AppDesignModifier(screen: screen)) }
}

// MARK: - Building blocks shared by every screen

extension AppTheme {
    static let text = AppDesign.color("text") ?? .primary
    static let muted = AppDesign.color("muted") ?? .secondary

    /// Filled buttons follow the screen's own accent when it has one.
    static func fill(in screen: String) -> Color {
        AppDesign.current.screens?[screen]?.accent == nil ? button : accent(in: screen)
    }

    static func onFill(in screen: String) -> Color {
        guard let hex = AppDesign.current.screens?[screen]?.accent, let color = AppDesign.uiColor(hex: hex) else { return buttonText }
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: nil)
        return 0.299 * red + 0.587 * green + 0.114 * blue > 0.6 ? .black : .white
    }

    static var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "DARK RESET"
    }
}

private struct OpenScreenKey: EnvironmentKey {
    static let defaultValue: (String) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Jumps to another tab by the name design.json gives it.
    var openScreen: (String) -> Void {
        get { self[OpenScreenKey.self] }
        set { self[OpenScreenKey.self] = newValue }
    }
}

struct AppRoundButton: View {
    let icon: String
    let label: String
    var busy = false
    let action: () -> Void
    @Environment(\.appScreen) private var screen

    var body: some View {
        Button(action: action) {
            Group {
                if busy { ProgressView().controlSize(.small) } else { Image(systemName: icon).font(.system(size: 17, weight: .bold)) }
            }
            .foregroundStyle(AppTheme.text(in: screen))
            .frame(width: 46, height: 46)
            .background { DarkCrystalSurface(radius: 100) }
        }
        .buttonStyle(CrystalPressStyle())
        .disabled(busy)
        .accessibilityLabel(label)
    }
}

/// The big title that replaces the navigation bar.
struct AppHeadline<Actions: View>: View {
    let title: String
    @ViewBuilder var actions: Actions
    @Environment(\.appScreen) private var screen

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 34, weight: .heavy))
                .foregroundStyle(AppTheme.text(in: screen))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            actions
        }
        .frame(minHeight: 46)
    }
}

struct AppRing: View {
    let progress: Double
    let value: String
    let caption: String
    var width: CGFloat = 9
    @Environment(\.appScreen) private var screen

    var body: some View {
        ZStack {
            Circle().stroke(AppTheme.text(in: screen).opacity(0.10), lineWidth: width)
            Circle()
                .trim(from: 0, to: min(max(progress, 0.015), 1))
                .stroke(AppTheme.accent(in: screen), style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(value).font(.system(size: 30, weight: .heavy)).monospacedDigit().foregroundStyle(AppTheme.text(in: screen))
                Text(caption).font(.caption.weight(.semibold)).foregroundStyle(AppTheme.muted(in: screen))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(width + 6)
        }
        .padding(width / 2)
        .accessibilityElement(children: .combine)
    }
}


/// The character on a lit stage, or the app's logo when there is none or no connection.
struct AppStage: View {
    let height: CGFloat
    var word: String?
    var canTurn = true
    @Environment(\.appScreen) private var screen
    @Environment(\.isStageCovered) private var isCovered
    @State private var isReady = false
    @State private var isTurning = false

    var body: some View {
        let accent = AppTheme.accent(in: screen)
        ZStack {
            RadialGradient(
                colors: [accent.opacity(0.60), accent.opacity(0.18), accent.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.46), startRadius: 0, endRadius: height * 0.46
            )
            if let word {
                Text(word.uppercased())
                    .font(.system(size: 132, weight: .black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.2)
                    .foregroundStyle(LinearGradient(
                        colors: [AppTheme.text(in: screen).opacity(0.34), AppTheme.text(in: screen).opacity(0.04)], startPoint: .top, endPoint: .bottom
                    ))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.horizontal, 24)
                    .padding(.top, 40)
                    .accessibilityHidden(true)
            }
            Ellipse()
                .fill(RadialGradient(colors: [accent.opacity(0.75), accent.opacity(0)], center: .center, startRadius: 0, endRadius: height * 0.34))
                .frame(width: height * 0.72, height: height * 0.13)
                .frame(maxHeight: .infinity, alignment: .bottom)
            if !isCovered, let model = AppDesign.character(in: screen) {
                // Drawn larger and scaled down, so the player's own buttons and credit stay small.
                GeometryReader { area in
                    Group {
                        if model == "local:bundle" {
                            LocalBundleStage(isReady: $isReady)
                        } else if model == "local:sukuna" {
                            LocalSukunaStage(isReady: $isReady)
                        } else {
                            StageModel(id: model, isReady: $isReady)
                        }
                    }
                    .frame(width: area.size.width * 1.8, height: area.size.height * 1.8)
                    .scaleEffect(1 / 1.8, anchor: .topLeading)
                }
                .opacity(isReady ? 1 : 0)
                .allowsHitTesting(isTurning)
                .accessibilityHidden(true)
            }
            if !isReady {
                AppLogo(size: height * 0.42)
                    .shadow(color: accent.opacity(0.7), radius: 34, y: 10)
                    .transition(.opacity)
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            if isReady && canTurn {
                Button { isTurning.toggle() } label: {
                    Image(systemName: isTurning ? "checkmark" : "rotate.3d")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(isTurning ? AppTheme.onFill(in: screen) : AppTheme.text(in: screen))
                        .frame(width: 44, height: 44)
                        .background(isTurning ? AppTheme.fill(in: screen) : AppTheme.text(in: screen).opacity(0.10), in: Circle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 16)
                .padding(.top, height * 0.34)
                .accessibilityLabel(isTurning ? "Terminar de girar" : "Girar el personaje")
            }
        }
        .animation(.easeOut(duration: 0.45), value: isReady)
    }
}

private struct StageCoveredKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// The welcome screen is drawn over the app, which must not ask for the player meanwhile.
    var isStageCovered: Bool {
        get { self[StageCoveredKey.self] }
        set { self[StageCoveredKey.self] = newValue }
    }
}

/// Shows the one player of the app: it is loaded once and moves to whichever stage is on screen.
private struct StageModel: UIViewRepresentable {
    let id: String
    @Binding var isReady: Bool

    func makeUIView(context: Context) -> StageHolder { StageHolder() }

    func updateUIView(_ holder: StageHolder, context: Context) {
        let ready = $isReady
        if holder.id != id {
            StagePlayer.leave(holder)
            holder.id = id
            if holder.window != nil { StagePlayer.of(id).enter(holder) }
        }
        holder.onReady = { value in
            if ready.wrappedValue != value { ready.wrappedValue = value }
        }
        StagePlayer.of(id).show(holder)
    }

    static func dismantleUIView(_ holder: StageHolder, coordinator: ()) { StagePlayer.leave(holder) }
}

private struct LocalSukunaStage: UIViewRepresentable {
    @Binding var isReady: Bool

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false
        let scene = makeScene()
        view.scene = scene
        // SceneKit can nest OBJ geometry several levels deep; the OBJ is
        // already bundled, so let the stage reveal it after assigning the scene.
        isReady = true
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {}

    private func makeScene() -> SCNScene {
        let urls = [
            Bundle.main.url(forResource: "sukuna", withExtension: "obj"),
            Bundle.main.url(forResource: "sukuna free fire/sukuna", withExtension: "obj"),
            Bundle.main.url(forResource: "sukuna", withExtension: "obj", subdirectory: "Models/Sukuna/sukuna free fire"),
            // Xcode may flatten files from a folder when copying resources.
            Bundle.main.urls(forResourcesWithExtension: "obj", subdirectory: nil)?.first
        ].compactMap { $0 }
        // Some Blender OBJ exports trigger SceneKit's strict consistency check
        // even though the geometry is valid. Load permissively so the model is
        // not replaced by the stage logo on iOS.
        let scene = urls.lazy.compactMap { try? SCNScene(url: $0, options: nil) }.first ?? SCNScene()
        scene.background.contents = UIColor.clear

        let bounds = scene.rootNode.boundingBox
        let minimum = bounds.min
        let maximum = bounds.max
        let center = SCNVector3(
            (minimum.x + maximum.x) / 2,
            (minimum.y + maximum.y) / 2,
            (minimum.z + maximum.z) / 2
        )
        scene.rootNode.childNodes.forEach {
            $0.position = SCNVector3(-center.x, -center.y, -center.z)
        }

        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 32
        camera.position = SCNVector3(0, 1.0, 4.6)
        camera.look(at: SCNVector3(0, 0.9, 0))
        scene.rootNode.addChildNode(camera)
        // The downloaded model is already normalized to roughly one unit tall.
        // Scaling the whole scene would also scale the camera and lights, which
        // can make an otherwise valid model appear off-screen.

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .area
        key.light?.intensity = 900
        key.light?.color = UIColor.white
        key.position = SCNVector3(-3, 4, 4)
        scene.rootNode.addChildNode(key)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .omni
        fill.light?.intensity = 500
        fill.light?.color = UIColor(red: 0.25, green: 0.78, blue: 0.72, alpha: 1)
        fill.position = SCNVector3(3, 1.5, 2)
        scene.rootNode.addChildNode(fill)
        return scene
    }
}

private struct LocalBundleStage: UIViewRepresentable {
    @Binding var isReady: Bool

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        let scene = SCNScene()
        if let url = Bundle.main.url(forResource: "FREE_FIRE_NEW_MONE_HIEST_BUNDLE_CRIMISON_BUNDLE", withExtension: "usdz"),
           let loaded = try? SCNScene(url: url, options: nil) {
            scene.rootNode.addChildNode(loaded.rootNode.clone())
        }
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 32
        camera.position = SCNVector3(0, 1.0, 4.2)
        camera.look(at: SCNVector3(0, 0.9, 0))
        scene.rootNode.addChildNode(camera)
        let light = SCNNode()
        light.light = SCNLight()
        light.light?.type = .omni
        light.light?.intensity = 1000
        light.position = SCNVector3(2, 3, 4)
        scene.rootNode.addChildNode(light)
        view.scene = scene
        isReady = true
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {}
}

private final class StageHolder: UIView {
    var id = ""
    var onReady: ((Bool) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { StagePlayer.leave(self) } else if !id.isEmpty { StagePlayer.of(id).enter(self) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        subviews.first?.frame = bounds
    }
}

/// Sketchfab's own player. The author is credited in the profile, as the licence asks.
private final class StagePlayer: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    /// Screens can have different characters; the two last used stay loaded.
    private static var players: [StagePlayer] = []

    static func of(_ id: String) -> StagePlayer {
        let player = players.first { $0.id == id } ?? StagePlayer(id: id)
        players.removeAll { $0 === player }
        players.append(player)
        if players.count > 2, let old = players.firstIndex(where: { $0.holders.isEmpty }) { players.remove(at: old).close() }
        return player
    }

    static func leave(_ holder: StageHolder) { players.first { $0.id == holder.id }?.leave(holder) }

    /// The player only talks to a page with an address. Nothing is requested from it.
    private static let page = URL(string: "https://filadelfia.app/stage")!
    /// The player folds its title and buttons away by itself a few seconds after it starts.
    private static let settleTime: TimeInterval = 4

    private var view: WKWebView?
    private let id: String
    private var isReady = false
    private var round = 0
    /// The stages on screen. The last one to appear has the player, and gives it back when it goes.
    private var holders: [StageHolder] = []

    init(id: String) {
        self.id = id
        super.init()
    }

    private func close() {
        view?.configuration.userContentController.removeAllScriptMessageHandlers()
        view?.removeFromSuperview()
        view = nil
    }

    func enter(_ next: StageHolder) {
        holders.removeAll { $0 === next }
        holders.append(next)
        show(next)
    }

    func leave(_ old: StageHolder) {
        holders.removeAll { $0 === old }
        if let last = holders.last { show(last) }
    }

    func show(_ holder: StageHolder) {
        guard holder === holders.last else { return }
        if view == nil { start() }
        if let view, view.superview !== holder {
            view.frame = holder.bounds
            holder.addSubview(view)
        }
        tell()
    }

    private func start() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.add(self, name: "stage")
        let made = WKWebView(frame: .zero, configuration: configuration)
        made.isOpaque = false
        made.backgroundColor = .clear
        made.scrollView.backgroundColor = .clear
        made.scrollView.isScrollEnabled = false
        made.scrollView.contentInsetAdjustmentBehavior = .never
        made.navigationDelegate = self
        view = made
        load()
    }

    private func load() {
        isReady = false
        round += 1
        // `id` is 32 hexadecimal digits, checked by AppDesign.character(in:).
        view?.loadHTMLString("""
        <!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>html,body,iframe{margin:0;width:100%;height:100%;border:0;background:transparent;overflow:hidden}</style>
        <iframe id="player" allow="autoplay; fullscreen; xr-spatial-tracking"></iframe>
        <script src="https://static.sketchfab.com/api/sketchfab-viewer-1.12.1.js"></script>
        <script>
        new Sketchfab("1.12.1", document.getElementById("player")).init("\(id)", {
          autostart: 1, autospin: 0.25, transparent: 1, preload: 1, dnt: 1, scrollwheel: 0, ui_theme: "dark",
          ui_hint: 0, ui_infos: 0, ui_controls: 0, ui_stop: 0,
          success: function (api) {
            api.start();
            api.addEventListener("viewerready", function () { webkit.messageHandlers.stage.postMessage("ready"); });
          }
        });
        </script>
        """, baseURL: Self.page)
        tell()
    }

    private func tell() {
        let holder = holders.last, value = isReady
        DispatchQueue.main.async { holder?.onReady?(value) }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        let current = round
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settleTime) { [weak self] in
            guard let self, self.round == current else { return }
            self.isReady = true
            self.tell()
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let isOurs = action.request.url?.host == Self.page.host || action.request.url == Self.page || action.targetFrame?.isMainFrame == false
        decisionHandler(isOurs ? .allow : .cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }
}

/// What holds the login and the welcome: a sheet from below, a floating card or nothing.
struct LoginPanel: ViewModifier {
    var isCentered = false

    @ViewBuilder
    func body(content: Content) -> some View {
        let style = AppDesign.current.screens?["login"]?.panel ?? (isCentered ? "clear" : "")
        if style == "card" {
            content.padding(24).appCard(36).padding(.horizontal, 14).padding(.bottom, 34)
        } else {
            content.padding(24).padding(.bottom, 24).background {
                if style != "clear" {
                    let shape = UnevenPanel(radius: AppTheme.corner(36, in: "login"))
                    shape.fill(AppTheme.card(in: "login"))
                        .overlay { shape.stroke(AppTheme.accent(in: "login").opacity(0.35), lineWidth: 1) }
                }
            }
        }
    }
}

struct LoginField: ViewModifier {
    let isFocused: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        let style = AppDesign.current.screens?["login"]?.field
        let text = AppTheme.text(in: "login")
        let edge = isFocused ? AppTheme.accent(in: "login") : text.opacity(style == nil ? 0.12 : 0.30)
        let shape = RoundedRectangle(cornerRadius: AppTheme.corner(20, in: "login"), style: .continuous)
        if style == "line" {
            content.overlay(alignment: .bottom) { edge.frame(height: 2) }
        } else {
            content.background(text.opacity(style == "outline" ? 0 : 0.07), in: shape)
                .overlay { shape.strokeBorder(edge, lineWidth: isFocused ? 2 : 1) }
        }
    }
}

/// One of the installed functions as a poster.
struct FunctionPoster: View {
    let name: String
    let detail: String
    let icon: String
    let isOn: Bool
    var isLocked = false
    var wide = false
    @Environment(\.appScreen) private var screen

    var body: some View {
        let accent = AppTheme.accent(in: screen)
        let tile = Image(systemName: isLocked ? "lock.fill" : icon)
            .font(.system(size: wide ? 18 : 22, weight: .bold))
            .foregroundStyle(isOn ? AppTheme.onFill(in: screen) : accent)
            .frame(width: wide ? 44 : 50, height: wide ? 44 : 50)
            .background(isOn ? AppTheme.fill(in: screen) : accent.opacity(0.16), in: RoundedRectangle(cornerRadius: AppTheme.corner(15, in: screen), style: .continuous))
        let state = Text(isLocked ? "Con clave" : isOn ? "ON" : "OFF")
            .font(.caption2.weight(.heavy))
            .foregroundStyle(isOn ? AppTheme.status : AppTheme.muted(in: screen))
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background((isOn ? AppTheme.status : AppTheme.text(in: screen)).opacity(0.13), in: Capsule())
        let words = VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.subheadline.weight(.bold)).foregroundStyle(AppTheme.text(in: screen)).lineLimit(2).multilineTextAlignment(.leading)
            Text(detail).font(.caption).foregroundStyle(AppTheme.muted(in: screen)).lineLimit(1)
        }
        Group {
            if wide {
                HStack(spacing: 13) { tile; words; Spacer(minLength: 4); state }.padding(12)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) { tile; Spacer(minLength: 0); state }
                    Spacer(minLength: 14)
                    words
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 158)
            }
        }
        .appCard(22)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    static func symbol(for name: String) -> String {
        let name = name.uppercased()
        if name.contains("ANTENA") { return "antenna.radiowaves.left.and.right" }
        if name.contains("HOLO") { return "cube.transparent.fill" }
        if name.contains("BALA") { return "bolt.fill" }
        if name.contains("DRAG") { return "hand.draw.fill" }
        if name.contains("TEXTURA") || name.contains("ZELIKA") || name.contains("FREESTYLE") { return "tshirt.fill" }
        return "scope"
    }
}

/// Page of one function: what it is, how it is, and the one button that matters.
struct FunctionDetail: View {
    let name: String
    let detail: String
    let isOn: Bool
    let isWorking: Bool
    let labels: (state: String, apply: String, restore: String)
    let onApply: () -> Void
    let onRestore: () -> Void

    var body: some View {
        let accent = AppTheme.accent(in: "functions")
        VStack(spacing: 26) {
            Image(systemName: isOn ? "checkmark" : FunctionPoster.symbol(for: name))
                .font(.system(size: 62, weight: .heavy))
                .foregroundStyle(isOn ? AppTheme.onFill(in: "functions") : accent)
                .frame(width: 168, height: 168)
                .background(isOn ? AppTheme.fill(in: "functions") : accent.opacity(0.15), in: Circle())
                .overlay { Circle().stroke(accent.opacity(0.35), lineWidth: 2).padding(-14) }
                .shadow(color: accent.opacity(isOn ? 0.6 : 0.25), radius: 40)
                .padding(.top, 44)
            VStack(spacing: 8) {
                Text(name)
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(AppTheme.text(in: "functions"))
                    .multilineTextAlignment(.center)
                Text(detail).font(.subheadline).foregroundStyle(AppTheme.muted(in: "functions")).multilineTextAlignment(.center)
                Text(labels.state)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(isOn ? AppTheme.status : AppTheme.muted(in: "functions"))
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background((isOn ? AppTheme.status : AppTheme.text(in: "functions")).opacity(0.13), in: Capsule())
                    .padding(.top, 6)
            }
            Button(action: isOn ? onRestore : onApply) {
                Group {
                    if isWorking { ProgressView().tint(AppTheme.onFill(in: "functions")) } else {
                        Text(isOn ? labels.restore : labels.apply).font(.headline.weight(.heavy))
                    }
                }
                .foregroundStyle(isOn && !isWorking ? AppTheme.text(in: "functions") : AppTheme.onFill(in: "functions"))
                .frame(maxWidth: .infinity)
                .frame(height: 60)
                .background(isOn && !isWorking ? AppTheme.text(in: "functions").opacity(0.10) : AppTheme.fill(in: "functions"), in: AppTheme.buttonShape(in: "functions"))
            }
            .buttonStyle(.plain)
            .disabled(isWorking)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity)
    }
}


// MARK: - Respuesta visual al tocar

struct FiladelfiaTouchSparks: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        GeometryReader { area in
            if !reduceMotion {
                ZStack {
                    ForEach(0..<10) { i in
                        let angle = Double(i) * .pi * 2 / 10
                        Circle()
                            .fill(color)
                            .frame(width: i.isMultiple(of: 3) ? 4 : 2.5,
                                   height: i.isMultiple(of: 3) ? 4 : 2.5)
                            .position(
                                x: area.size.width / 2 + cos(angle) * (expanded ? area.size.width * 0.52 : 8),
                                y: area.size.height / 2 + sin(angle) * (expanded ? area.size.height * 0.62 : 6)
                            )
                            .opacity(expanded ? 0 : 0.9)
                    }
                }
                .onAppear {
                    withAnimation(.easeOut(duration: 0.48)) { expanded = true }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct FiladelfiaHomeButtonStyle: ButtonStyle {
    var color = Color.white

    func makeBody(configuration: Configuration) -> some View {
        CrystalPressStyle().makeBody(configuration: configuration)
    }
}

/// Smoked glass shared by module cards, profile controls and the tab bar.
struct DarkCrystalSurface: View {
    var radius: CGFloat = 22
    var selected = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape
            .fill(Color(red: 0.012, green: 0.014, blue: 0.020))
            .overlay {
                if !reduceTransparency { shape.fill(.ultraThinMaterial).opacity(0.28) }
            }
            .overlay {
                shape.fill(LinearGradient(
                    colors: [Color.blue.opacity(selected ? 0.10 : 0.035), Color.blue.opacity(0.012), .black.opacity(0.24)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
            }
            .overlay {
                shape.strokeBorder(LinearGradient(
                    colors: [Color(red: 0.08, green: 0.42, blue: 1.0).opacity(selected ? 0.70 : 0.34), Color.blue.opacity(0.08), Color(red: 0.08, green: 0.42, blue: 1.0).opacity(selected ? 0.44 : 0.20)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ), lineWidth: 1)
            }
            .background { shape.fill(.white.opacity(0.12)).offset(y: 2) }
            .shadow(color: Color.blue.opacity(selected ? 0.32 : 0.16), radius: selected ? 16 : 10, y: 6)
            .allowsHitTesting(false)
    }
}

struct DarkCrystalSwitch: View {
    let isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: [Color(white: isOn ? 0.36 : 0.19), Color(white: isOn ? 0.23 : 0.12)], startPoint: .top, endPoint: .bottom))
            .overlay(Capsule().strokeBorder(.white.opacity(isOn ? 0.36 : 0.25), lineWidth: 1))
            .overlay {
                Circle()
                    .fill(LinearGradient(colors: [Color(white: isOn ? 1 : 0.76), Color(white: isOn ? 0.88 : 0.57)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 22, height: 22)
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
                    .offset(x: isOn ? 12 : -12)
            }
            .frame(width: 54, height: 30)
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.8), value: isOn)
            .accessibilityHidden(true)
    }
}

struct CrystalPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CrystalPressBody(configuration: configuration)
    }
}

private struct CrystalPressBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .brightness(configuration.isPressed ? 0.035 : 0)
            .animation(reduceMotion ? nil : .spring(response: 0.23, dampingFraction: 0.8), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.65)
                    AudioServicesPlaySystemSound(1104)
                }
            }
    }
}

private struct FiladelfiaHomeButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burst = 0
    @State private var showSparks = false

    var body: some View {
        configuration.label
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.white.opacity(configuration.isPressed ? 0.18 : 0.08))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(.white.opacity(0.30), lineWidth: 0.8)
                    }
                    .allowsHitTesting(false)
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.965 : 1)
            .opacity(configuration.isPressed ? 0.83 : 1)
            .overlay {
                if showSparks {
                    FiladelfiaTouchSparks(color: color)
                        .id(burst)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.74),
                       value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    burst += 1
                    showSparks = true
                }
            }
            .task(id: burst) {
                guard burst > 0 else { return }
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard !Task.isCancelled else { return }
                showSparks = false
            }
    }
}
