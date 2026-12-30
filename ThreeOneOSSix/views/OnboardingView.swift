import SwiftUI

/// Shown once, before the login: whether this iPhone works, which versions do,
/// and the signing requirement where the app needs it.
struct OnboardingView: View {
    @Environment(\.appLanguage) private var language
    var onComplete: () -> Void

    private var rejection: RejectionReason.Reason? {
        let version = AppInfo.versionTuple
        return RejectionReason.make(
            major: version.major, minor: version.minor, patch: version.patch,
            build: AppInfo.osBuild,
            osVersion: "iOS \(AppInfo.osVersion) (\(AppInfo.osBuild))",
            isA10: DeviceCPU.isA10
        )
    }

    // 27.3 is on its own because only one build of it works.
    private let versions = [
        ("iOS 17", ExploitSupportPolicy.verifiedIOS17Range),
        ("iOS 18", ExploitSupportPolicy.verifiedIOS18Range),
        ("iOS 26", "\(ExploitSupportPolicy.verifiedIOS26BadQueryRange)\n\(ExploitSupportPolicy.verifiedIOS26WorseQueryRange)"),
        ("iOS 27", "\(ExploitSupportPolicy.verifiedIOS27Range)\n\(ExploitSupportPolicy.verifiedIOS27BuildGatedRange)"),
    ]

    var body: some View {
        GeometryReader { area in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    AppStage(height: max(area.size.height * 0.40, 170), word: AppTheme.appName, canTurn: false)
                    panel
                }
                .frame(minHeight: area.size.height, alignment: .bottom)
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .background { AppCanvas() }
        .environment(\.appScreen, "login")
        .appDesign(in: "login")
        .tint(AppTheme.accent(in: "login"))
    }

    private var panel: some View {
        let rejection = rejection
        return VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: rejection == nil ? "checkmark" : "xmark")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(rejection == nil ? AppTheme.onFill(in: "login") : .white)
                    .frame(width: 54, height: 54)
                    .background(rejection == nil ? AppTheme.fill(in: "login") : .red, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(language.text(rejection == nil ? "onboarding.support_ok" : "onboarding.support_no"))
                        .font(.system(size: 24, weight: .heavy))
                        .foregroundStyle(AppTheme.text(in: "login"))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("iOS \(AppInfo.osVersion) (\(AppInfo.osBuild))")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.muted(in: "login"))
                }
            }
            if let rejection {
                Text(language.text(rejection.key, arguments: rejection.arguments))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.text(in: "login"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: 8) {
                ForEach(versions, id: \.0) { version in
                    VStack(spacing: 4) {
                        Text(version.0).font(.footnote.weight(.heavy)).foregroundStyle(AppTheme.text(in: "login"))
                        Text(version.1).font(.caption2).foregroundStyle(AppTheme.muted(in: "login")).multilineTextAlignment(.center)
                    }
                    .minimumScaleFactor(0.7)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(AppTheme.text(in: "login").opacity(0.07), in: RoundedRectangle(cornerRadius: AppTheme.corner(16, in: "login"), style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            // Older systems use another method that needs no App Group.
            if SandboxAccess.needsWorseQuery {
                Label {
                    Text(language.text("onboarding.install_message")).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "signature").foregroundStyle(AppTheme.accent(in: "login"))
                }
                .font(.footnote)
                .foregroundStyle(AppTheme.muted(in: "login"))
            }
            Button(action: onComplete) {
                HStack(spacing: 10) {
                    Text(language.text("onboarding.start")).font(.headline.weight(.heavy))
                    Image(systemName: "arrow.right").font(.system(size: 16, weight: .heavy))
                }
                .foregroundStyle(AppTheme.onFill(in: "login"))
                .frame(maxWidth: .infinity)
                .frame(height: 60)
                .background(AppTheme.fill(in: "login"), in: AppTheme.buttonShape(in: "login"))
            }
            .buttonStyle(.plain)
        }
        .modifier(LoginPanel())
    }
}
