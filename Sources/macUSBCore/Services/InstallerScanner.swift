import Foundation

public struct InstallerScanner: Sendable {
    public init() {}

    /// Scans standard application directories, mounted local volumes (`<vol>/Applications` and `<vol>`),
    /// and any user-selected extra folders for valid macOS Installer apps and packages.
    public func scanDefaultLocations(extraDirectories: [URL] = []) async -> [InstallerApp] {
        await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var searchDirs = [URL(fileURLWithPath: "/Applications", isDirectory: true)]
            let userApps = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
            if fm.fileExists(atPath: userApps.path) {
                searchDirs.append(userApps)
            }
            for extra in extraDirectories where fm.fileExists(atPath: extra.path) {
                searchDirs.append(extra)
            }

            // Also scan other mounted local volumes so installers installed to external disks are auto-detected.
            if let volumes = fm.mountedVolumeURLs(
                includingResourceValuesForKeys: [.volumeIsLocalKey, .volumeIsBrowsableKey],
                options: [.skipHiddenVolumes]
            ) {
                for vol in volumes {
                    let path = vol.standardizedFileURL.path
                    if path == "/" || path.hasPrefix("/System/Volumes") { continue }
                    if path.hasPrefix("/Volumes/Recovery") || path.hasPrefix("/Volumes/Shared Support") { continue }
                    if path.lowercased().hasPrefix("/volumes/install macos") { continue }
                    if let values = try? vol.resourceValues(forKeys: [.volumeIsLocalKey]),
                       values.volumeIsLocal == false { continue }

                    let volApps = vol.appendingPathComponent("Applications", isDirectory: true)
                    if fm.fileExists(atPath: volApps.path) {
                        searchDirs.append(volApps)
                    }
                    searchDirs.append(vol)
                }
            }

            var results: [InstallerApp] = []
            var seenPaths = Set<String>()
            var seenSearchDirs = Set<String>()

            for dir in searchDirs {
                let canonicalDir = dir.standardizedFileURL.path
                guard seenSearchDirs.insert(canonicalDir).inserted else { continue }
                guard let entries = try? fm.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles]
                ) else { continue }

                for entry in entries {
                    let canonical = entry.standardizedFileURL.path
                    guard !seenPaths.contains(canonical) else { continue }
                    let ext = entry.pathExtension.lowercased()
                    let name = entry.deletingPathExtension().lastPathComponent

                    if ext == "app",
                       (name.localizedCaseInsensitiveContains("Install macOS")
                        || name.localizedCaseInsensitiveContains("Install OS X")),
                       let app = self.validateInstaller(at: entry) {
                        seenPaths.insert(canonical)
                        results.append(app)
                    } else if ext == "pkg",
                              name.localizedCaseInsensitiveContains("InstallAssistant"),
                              let pkg = self.parsePackageInstaller(at: entry) {
                        seenPaths.insert(canonical)
                        results.append(pkg)
                    }
                }
            }

            return results.sorted {
                if $0.isReadyForUSB != $1.isReadyForUSB {
                    return $0.isReadyForUSB
                }
                return $0.version.compare($1.version, options: .numeric) == .orderedDescending
            }
        }.value
    }

    /// Parses a downloaded `InstallAssistant-*.pkg` file into an `InstallerApp` record.
    public func parsePackageInstaller(at url: URL) -> InstallerApp? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return nil }
        let attrs = try? fm.attributesOfItem(atPath: url.path)
        let sizeBytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

        // Expected naming: InstallAssistant-macOS-Sequoia-15.8.4-24H326.pkg
        let baseName = url.deletingPathExtension().lastPathComponent
        var displayName = baseName.replacingOccurrences(of: "InstallAssistant-", with: "")
            .replacingOccurrences(of: "-", with: " ")
        var version = "패키지"
        var build: String?

        if let verRange = baseName.range(of: #"\d+\.\d+(?:\.\d+)?"#, options: .regularExpression) {
            version = String(baseName[verRange])
        }
        if let buildRange = baseName.range(of: #"[0-9]{2}[A-Z][0-9]+[a-z]?$"#, options: .regularExpression) {
            build = String(baseName[buildRange])
        }
        if displayName.isEmpty {
            displayName = baseName
        }

        return InstallerApp(
            url: url,
            displayName: displayName,
            version: version,
            build: build,
            sizeBytes: sizeBytes,
            createInstallMediaURL: nil,
            kind: .package
        )
    }

    /// Validates a specific `.app` bundle URL and extracts its metadata if it contains
    /// both `createinstallmedia` and `SharedSupport.dmg` (or legacy `InstallESD.dmg`).
    public func validateInstaller(at url: URL) -> InstallerApp? {
        let fm = FileManager.default
        let toolURL = url
            .appendingPathComponent("Contents/Resources/createinstallmedia")

        guard fm.isExecutableFile(atPath: toolURL.path) else {
            return nil
        }

        let sharedSupportDMG = url.appendingPathComponent("Contents/SharedSupport/SharedSupport.dmg")
        let legacyInstallESD = url.appendingPathComponent("Contents/SharedSupport/InstallESD.dmg")
        guard fm.fileExists(atPath: sharedSupportDMG.path) || fm.fileExists(atPath: legacyInstallESD.path) else {
            return nil
        }

        let infoPlistURL = url.appendingPathComponent("Contents/Info.plist")
        var displayName = url.deletingPathExtension().lastPathComponent
        var version = "알 수 없음"
        var build: String?

        if let data = try? Data(contentsOf: infoPlistURL),
           let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
            if let name = (plist["CFBundleDisplayName"] as? String) ?? (plist["CFBundleName"] as? String),
               !name.isEmpty {
                displayName = name
            }
            if let ver = (plist["DTPlatformVersion"] as? String)
                ?? (plist["CFBundleShortVersionString"] as? String),
               !ver.isEmpty {
                version = ver
            }
            if let dtBuild = plist["DTPlatformBuild"] as? String, !dtBuild.isEmpty {
                build = dtBuild
            } else if let bundleVer = plist["CFBundleVersion"] as? String, !bundleVer.isEmpty {
                build = bundleVer
            }
        }

        let sizeBytes = Self.directorySize(at: url)
        return InstallerApp(
            url: url,
            displayName: displayName,
            version: version,
            build: build,
            sizeBytes: sizeBytes,
            createInstallMediaURL: toolURL
        )
    }

    private static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        // Fast path: check SharedSupport/InstallESD.dmg or InstallInfo.plist? Prefer quick enumeration of top-level SharedSupport.
        let sharedSupport = url.appendingPathComponent("Contents/SharedSupport", isDirectory: true)
        let targetURL = fm.fileExists(atPath: sharedSupport.path) ? sharedSupport : url

        guard let enumerator = fm.enumerator(
            at: targetURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize else { continue }
            total += Int64(size)
        }
        return total
    }
}
