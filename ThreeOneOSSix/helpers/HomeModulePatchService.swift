import Foundation

/// Binds the Home screen's aim modules (design.json) to the bundled .3106
/// packages and applies / restores them on the device with the same
/// transaction engine the patch manager uses (`DevicePatchService`).
///
/// Bundled packages are seeded into the on-device package store on launch
/// (see `ThreeOneOSSixApp.seedBundledPatches`). A module is "on" only while
/// its package has a live transaction receipt — the UI never invents state.
enum HomeModulePatchService {
    struct Failure: Error {
        let key: String
    }

    // MARK: - Module ↔ package matching

    /// Words that identify a module, paired with the words that identify the
    /// package belonging to it. Matching ignores case, accents and spaces.
    private static let vocabulary: [(module: [String], package: [String])] = [
        (["aimhead", "cabeza", "head"], ["aimhead"]),
        (["cuello", "neck"], ["cuello", "neck"]),
        (["pecho", "chest", "torso"], ["pecho", "chest"]),
        (["aimdrag", "drag"], ["aimdrag", "drag"]),
        (["balasmagica", "balamagica", "magica", "magic"], ["balamagica", "balasmagica", "magica"]),
        (["aimlock", "holo", "hologram", "holograma"], ["holo", "hologram", "aimlock"])
    ]

    static func normalize(_ raw: String) -> String {
        raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
            .unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(String.init)
            .joined()
            .lowercased()
    }

    static func packageTokens(for module: AppDesign.Module) -> [String] {
        let name = normalize(module.name)
        guard !name.isEmpty else { return [] }
        var tokens = [name]
        for entry in vocabulary where entry.module.contains(where: { name.contains($0) }) {
            tokens.append(contentsOf: entry.package)
        }
        return tokens
    }

    static func itemTokens(_ item: PatchLibraryItem) -> [String] {
        let filename = item.packageURL.deletingPathExtension().lastPathComponent
        let projectName = item.project?.name ?? ""
        return [normalize(filename), normalize(projectName)].filter { !$0.isEmpty }
    }

    /// Maps every Home module to a bundled package. A module whose name does
    /// not match anything takes the remaining package when the counts line up
    /// (the design calls a module "Aim Lock" while its package is "HOLO").
    static func resolve(
        modules: [AppDesign.Module],
        items: [PatchLibraryItem]
    ) -> [String: PatchLibraryItem] {
        var mapping: [String: PatchLibraryItem] = [:]
        var used = Set<UUID>()
        for module in modules {
            let tokens = packageTokens(for: module)
            guard !tokens.isEmpty else { continue }
            let hit = items.first { item in
                guard !used.contains(item.id) else { return false }
                let itemWords = itemTokens(item)
                return tokens.contains { token in
                    itemWords.contains { word in
                        word == token
                            || word.contains(token)
                            || (word.count >= 4 && token.contains(word))
                    }
                }
            }
            if let hit {
                mapping[module.id] = hit
                used.insert(hit.id)
            }
        }

        let pendingModules = modules.filter { mapping[$0.id] == nil }
        let pendingItems = items.filter { !used.contains($0.id) }
        if !pendingModules.isEmpty, pendingModules.count == pendingItems.count {
            for (module, item) in zip(pendingModules, pendingItems) {
                mapping[module.id] = item
            }
        }
        return mapping
    }

    // MARK: - State

    static func isApplied(_ item: PatchLibraryItem) -> Bool {
        DevicePatchService.latestReceipt(projectID: item.id) != nil
    }

    /// The module whose patch is currently written to the target app, if any.
    static func activeModuleID(
        modules: [AppDesign.Module],
        items: [PatchLibraryItem]
    ) -> String? {
        let mapping = resolve(modules: modules, items: items)
        return modules.first { module in
            guard let item = mapping[module.id] else { return false }
            return isApplied(item)
        }?.id
    }

    // MARK: - Apply / restore

    /// Writes the module's patch. Home modules are exclusive: whatever other
    /// bundled patch is still applied is restored first, because the aim
    /// packages all replace the same assets bundle.
    static func activate(
        item: PatchLibraryItem,
        releasing items: [PatchLibraryItem]
    ) throws {
        guard let baseProject = item.project, item.canInspectContents else {
            throw Failure(key: "patch.error.private_password")
        }
        for other in items where other.id != item.id {
            if let receipt = DevicePatchService.latestReceipt(projectID: other.id) {
                try DevicePatchService.restore(receipt: receipt)
            }
        }
        let project = (try? PatchProjectLibrary.synchronizeWorkspace(item: item)) ?? baseProject
        _ = try DevicePatchService.apply(project: project)
    }

    /// Restores the original file. Throws `.restoreTargetsChanged` when the
    /// asset changed after the patch was applied (for example an app update);
    /// the Functions screen can then force the restore with confirmation.
    static func deactivate(item: PatchLibraryItem) throws {
        guard let receipt = DevicePatchService.latestReceipt(projectID: item.id) else { return }
        try DevicePatchService.restore(receipt: receipt)
    }
}
