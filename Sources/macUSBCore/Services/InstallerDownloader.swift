import Foundation

public struct InstallerDownloader: Sendable {
    public static let catalogURL = URL(
        string: "https://swscan.apple.com/content/catalogs/others/index-27-26-15-14-13-12-10.16-10.15-10.14-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog"
    )!

    public init() {}

    /// Fetches available full macOS installers from Apple via `softwareupdate --list-full-installers`.
    public func listAvailableInstallers() async throws -> [AvailableInstaller] {
        let output = try await runSoftwareUpdate(arguments: ["--list-full-installers"])
        return Self.parseInstallerList(output)
    }

    /// Parses the text output of `softwareupdate --list-full-installers`.
    public static func parseInstallerList(_ output: String) -> [AvailableInstaller] {
        var results: [AvailableInstaller] = []
        let lines = output.components(separatedBy: .newlines)

        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("* Title:") else { continue }

            let fields = line
                .dropFirst(2)
                .components(separatedBy: ", ")

            var map: [String: String] = [:]
            for field in fields {
                guard let idx = field.firstIndex(of: ":") else { continue }
                let key = field[..<idx].trimmingCharacters(in: .whitespaces)
                let val = field[field.index(after: idx)...].trimmingCharacters(in: .whitespaces)
                map[key] = val
            }

            guard let title = map["Title"],
                  let version = map["Version"],
                  let build = map["Build"] else { continue }

            let sizeBytes = parseSizeBytes(map["Size"] ?? "")
            let deferred = (map["Deferred"]?.uppercased() == "YES")

            results.append(AvailableInstaller(
                title: title,
                version: version,
                build: build,
                sizeBytes: sizeBytes,
                deferred: deferred
            ))
        }

        return results.sorted { $0.version.compare($1.version, options: .numeric) == .orderedDescending }
    }

    private static func parseSizeBytes(_ raw: String) -> Int64 {
        let cleaned = raw.trimmingCharacters(in: .whitespaces)
        if cleaned.hasSuffix("KiB"), let value = Double(cleaned.dropLast(3)) {
            return Int64(value * 1024)
        }
        if cleaned.hasSuffix("MiB"), let value = Double(cleaned.dropLast(3)) {
            return Int64(value * 1024 * 1024)
        }
        if cleaned.hasSuffix("GiB"), let value = Double(cleaned.dropLast(3)) {
            return Int64(value * 1024 * 1024 * 1024)
        }
        if cleaned.hasSuffix("KB"), let value = Double(cleaned.dropLast(2)) {
            return Int64(value * 1_000)
        }
        if cleaned.hasSuffix("MB"), let value = Double(cleaned.dropLast(2)) {
            return Int64(value * 1_000_000)
        }
        if cleaned.hasSuffix("GB"), let value = Double(cleaned.dropLast(2)) {
            return Int64(value * 1_000_000_000)
        }
        return Int64(cleaned) ?? 0
    }

    /// Parses progress lines like `Installing: 42.3%` or `curl --progress-bar` output `### 42.3%`.
    public static func parseDownloadProgress(_ line: String) -> Double? {
        guard let range = line.range(of: #"(\d+(?:\.\d+)?)%"#, options: .regularExpression) else {
            return nil
        }
        let numberString = line[range].dropLast()
        guard let value = Double(numberString) else { return nil }
        return min(max(value / 100.0, 0), 1)
    }

    /// Returns available disk space in bytes for the volume containing `url`.
    public static func availableSpaceBytes(at url: URL) -> Int64? {
        let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        if let important = values?.volumeAvailableCapacityForImportantUsage, important > 0 {
            return important
        }
        if let standard = values?.volumeAvailableCapacity {
            return Int64(standard)
        }
        return nil
    }

    /// Extracts `BUILD` and `VERSION` from a product `.dist` XML `<auxinfo>` section.
    public static func parseAuxInfo(from distXML: String) -> (version: String?, build: String?) {
        let version = extractTagValue(key: "VERSION", in: distXML)
        let build = extractTagValue(key: "BUILD", in: distXML)
        return (version, build)
    }

    private static func extractTagValue(key: String, in text: String) -> String? {
        let pattern = "<key>\(key)</key>\\s*<string>([^<]+)</string>"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Downloads Apple's official `InstallAssistant.pkg` directly into `destinationDirectory` via `curl`.
    /// Never delegates to `softwareupdate --fetch-full-installer`, so cancelling or quitting the app
    /// always stops the download immediately with zero background daemon leaks.
    public func downloadInstaller(
        item: AvailableInstaller,
        destinationDirectory: URL,
        onProgress: @escaping @Sendable (Double?, String) -> Void
    ) async throws -> DownloadResult {
        try await downloadPackageDirectly(
            item: item,
            destinationDirectory: destinationDirectory,
            onProgress: onProgress
        )
    }

    /// Direct download of Apple's official `InstallAssistant.pkg` into a user-selected folder.
    private func downloadPackageDirectly(
        item: AvailableInstaller,
        destinationDirectory: URL,
        onProgress: @escaping @Sendable (Double?, String) -> Void
    ) async throws -> DownloadResult {
        let requiredBytes = item.sizeBytes > 0 ? item.sizeBytes + 500_000_000 : 0
        if requiredBytes > 0,
           let destFree = Self.availableSpaceBytes(at: destinationDirectory),
           destFree < requiredBytes {
            let freeStr = ByteCountFormatter.string(fromByteCount: destFree, countStyle: .file)
            let reqStr = ByteCountFormatter.string(fromByteCount: requiredBytes, countStyle: .file)
            throw InstallerDownloadError.insufficientSpace(
                location: destinationDirectory.path,
                available: freeStr,
                required: reqStr
            )
        }

        onProgress(nil, "Apple 공식 카탈로그에서 다운로드 주소를 찾는 중...")
        let pkgURL = try await resolveInstallAssistantURL(version: item.version, build: item.build)

        let fm = FileManager.default
        if !fm.fileExists(atPath: destinationDirectory.path) {
            try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
        }

        let safeTitle = item.title.replacingOccurrences(of: " ", with: "-")
        let destinationFile = destinationDirectory
            .appendingPathComponent("InstallAssistant-\(safeTitle)-\(item.version)-\(item.build).pkg")
        let tempPartFile = destinationFile.appendingPathExtension("part")

        onProgress(0, "\(destinationFile.lastPathComponent) 직접 다운로드 중...")

        let processBox = ProcessBox()
        let stopMonitor = ManagedBool()
        let expectedBytes = item.sizeBytes

        let monitorTask = Task.detached(priority: .utility) {
            while !stopMonitor.value && !Task.isCancelled {
                if expectedBytes > 0,
                   let attrs = try? FileManager.default.attributesOfItem(atPath: tempPartFile.path),
                   let written = (attrs[.size] as? NSNumber)?.int64Value,
                   written > 0 {
                    let ratio = min(Double(written) / Double(expectedBytes), 0.995)
                    let writtenStr = ByteCountFormatter.string(fromByteCount: written, countStyle: .file)
                    let totalStr = ByteCountFormatter.string(fromByteCount: expectedBytes, countStyle: .file)
                    onProgress(ratio, "다운로드 중... \(writtenStr) / \(totalStr)")
                }
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
        }

        do {
            try await withTaskCancellationHandler {
                try await Task.detached(priority: .userInitiated) {
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                    process.arguments = [
                        "-sS",
                        "-L",
                        "--fail",
                        "-o", tempPartFile.path,
                        pkgURL.absoluteString
                    ]

                    let errPipe = Pipe()
                    process.standardOutput = Pipe()
                    process.standardError = errPipe

                    processBox.set(process)
                    try process.run()
                    process.waitUntilExit()

                    if Task.isCancelled || processBox.wasCancelled {
                        throw CancellationError()
                    }
                    if process.terminationStatus != 0 {
                        let data = errPipe.fileHandleForReading.readDataToEndOfFile()
                        let details = (String(data: data, encoding: .utf8) ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        throw InstallerDownloadError.commandFailed(
                            status: process.terminationStatus,
                            message: details.isEmpty ? "InstallAssistant.pkg 다운로드 중 오류가 발생했습니다." : details
                        )
                    }
                }.value
            } onCancel: {
                processBox.terminate()
            }
        } catch {
            stopMonitor.value = true
            await monitorTask.value
            // Automatically remove partial/corrupted leftover file on error or cancellation.
            try? FileManager.default.removeItem(at: tempPartFile)
            throw error
        }

        stopMonitor.value = true
        await monitorTask.value

        if fm.fileExists(atPath: destinationFile.path) {
            try fm.removeItem(at: destinationFile)
        }
        try fm.moveItem(at: tempPartFile, to: destinationFile)

        return .package(url: destinationFile)
    }

    /// Removes any leftover `.pkg.part` temporary download files inside `directory`.
    public static func cleanupPartialDownloads(in directory: URL) -> Int {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var removed = 0
        for item in items where item.lastPathComponent.hasPrefix("InstallAssistant-") && item.pathExtension == "part" {
            if (try? fm.removeItem(at: item)) != nil {
                removed += 1
            }
        }
        return removed
    }

    private func resolveInstallAssistantURL(version: String, build: String) async throws -> URL {
        let (data, response) = try await URLSession.shared.data(from: Self.catalogURL)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw InstallerDownloadError.catalogUnavailable
        }
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let products = plist["Products"] as? [String: [String: Any]] else {
            throw InstallerDownloadError.catalogUnavailable
        }

        // Collect all products containing InstallAssistant.pkg and a .dist URL
        var candidates: [(pkgURL: URL, distURL: URL)] = []
        for (_, product) in products {
            guard let packages = product["Packages"] as? [[String: Any]],
                  let iaPkg = packages.first(where: { ($0["URL"] as? String)?.hasSuffix("InstallAssistant.pkg") == true }),
                  let pkgString = iaPkg["URL"] as? String,
                  let pkgURL = URL(string: pkgString),
                  let distributions = product["Distributions"] as? [String: String],
                  let distString = distributions["English"] ?? distributions.values.first,
                  let distURL = URL(string: distString) else {
                continue
            }
            candidates.append((pkgURL, distURL))
        }

        for candidate in candidates {
            guard let (distData, _) = try? await URLSession.shared.data(from: candidate.distURL),
                  let distText = String(data: distData, encoding: .utf8) else {
                continue
            }
            let aux = Self.parseAuxInfo(from: distText)
            if aux.build == build && aux.version == version {
                return candidate.pkgURL
            }
            if aux.build == build {
                return candidate.pkgURL
            }
        }

        throw InstallerDownloadError.packageNotFound(version: version, build: build)
    }

    private func downloadViaSoftwareUpdate(
        item: AvailableInstaller,
        applicationsDir: URL,
        onProgress: @escaping @Sendable (Double?, String) -> Void
    ) async throws -> DownloadResult {
        let requiredBytes = item.sizeBytes > 0 ? item.sizeBytes + 2_000_000_000 : 0
        if requiredBytes > 0,
           let appsFree = Self.availableSpaceBytes(at: applicationsDir),
           appsFree < requiredBytes {
            let freeStr = ByteCountFormatter.string(fromByteCount: appsFree, countStyle: .file)
            let reqStr = ByteCountFormatter.string(fromByteCount: requiredBytes, countStyle: .file)
            throw InstallerDownloadError.insufficientSpace(
                location: "/Applications",
                available: freeStr,
                required: reqStr
            )
        }

        let beforeApps = Self.snapshotInstallerApps(in: applicationsDir)

        let processBox = ProcessBox()
        try await withTaskCancellationHandler {
            try await Task.detached(priority: .userInitiated) {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/sbin/softwareupdate")
                process.arguments = ["--fetch-full-installer", "--full-installer-version", item.version]

                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = pipe

                let handle = pipe.fileHandleForReading
                let buffer = LineBuffer()

                handle.readabilityHandler = { fh in
                    let chunk = fh.availableData
                    guard !chunk.isEmpty else { return }
                    if let last = buffer.appendAndExtractLastLine(chunk) {
                        let progress = Self.parseDownloadProgress(last)
                        onProgress(progress, last)
                    }
                }

                processBox.set(process)
                try process.run()
                process.waitUntilExit()
                handle.readabilityHandler = nil

                if Task.isCancelled || processBox.wasCancelled {
                    throw CancellationError()
                }
                if process.terminationStatus != 0 {
                    let details = buffer.errorSummary()
                    throw InstallerDownloadError.commandFailed(
                        status: process.terminationStatus,
                        message: details.isEmpty ? "다운로드 중 오류가 발생했습니다. 네트워크 연결과 디스크 여유 공간을 확인해 주세요." : details
                    )
                }
            }.value
        } onCancel: {
            processBox.terminate()
        }

        let afterApps = Self.snapshotInstallerApps(in: applicationsDir)
        let downloadedApp = afterApps.subtracting(beforeApps).first ?? afterApps.first
        return .installerApp(url: downloadedApp)
    }

    private static func snapshotInstallerApps(in directory: URL) -> Set<URL> {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return [] }
        return Set(items.filter { url in
            url.pathExtension == "app" &&
            url.deletingPathExtension().lastPathComponent.localizedCaseInsensitiveContains("Install macOS")
        })
    }

    private func runSoftwareUpdate(arguments: [String]) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/softwareupdate")
            process.arguments = arguments

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            try process.run()
            process.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""

            guard process.terminationStatus == 0 else {
                throw InstallerDownloadError.commandFailed(
                    status: process.terminationStatus,
                    message: output.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            return output
        }.value
    }
}

public enum DownloadResult: Sendable {
    case installerApp(url: URL?)
    case package(url: URL)
}

public enum InstallerDownloadError: LocalizedError, Sendable {
    case commandFailed(status: Int32, message: String)
    case insufficientSpace(location: String, available: String, required: String)
    case catalogUnavailable
    case packageNotFound(version: String, build: String)

    public var errorDescription: String? {
        switch self {
        case .commandFailed(let status, let message):
            return "다운로드 오류 (코드 \(status)): \(message)"
        case .insufficientSpace(let location, let available, let required):
            return "저장 폴더(\(location))의 여유 공간(\(available))이 권장 용량(\(required))보다 부족합니다. 다른 저장 폴더를 선택하거나 공간을 확보해 주세요."
        case .catalogUnavailable:
            return "Apple 공식 소프트웨어 카탈로그에 연결할 수 없습니다."
        case .packageNotFound(let version, let build):
            return "Apple 카탈로그에서 macOS \(version) (빌드 \(build)) InstallAssistant.pkg를 찾지 못했습니다."
        }
    }
}

private final class ManagedBool: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false

    var value: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return flag
        }
        set {
            lock.lock()
            flag = newValue
            lock.unlock()
        }
    }
}

private final class ProcessBox: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false

    var wasCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func set(_ process: Process) {
        lock.lock()
        self.process = process
        let shouldTerminate = cancelled
        lock.unlock()
        if shouldTerminate && process.isRunning {
            process.terminate()
        }
    }

    func terminate() {
        lock.lock()
        cancelled = true
        let current = process
        lock.unlock()
        if let current, current.isRunning {
            current.terminate()
        }
    }
}

private final class LineBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()
    private var history: [String] = []

    func appendAndExtractLastLine(_ chunk: Data) -> String? {
        lock.lock()
        defer { lock.unlock() }
        data.append(chunk)
        guard let text = String(data: data, encoding: .utf8) else { return nil }
        let lines = text.components(separatedBy: CharacterSet(charactersIn: "\r\n"))
        if lines.count > 1 {
            for line in lines.dropLast() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty {
                    history.append(trimmed)
                }
            }
            if history.count > 20 {
                history.removeFirst(history.count - 20)
            }
            let tail = lines.last ?? ""
            data = Data(tail.utf8)
        }
        return lines.last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?
            .trimmingCharacters(in: .whitespaces)
    }

    func errorSummary() -> String {
        lock.lock()
        defer { lock.unlock() }
        var combined = history
        if let tail = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !tail.isEmpty {
            combined.append(tail)
        }
        return combined.suffix(4).joined(separator: " / ")
    }
}
