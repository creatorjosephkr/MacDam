import SwiftUI
import AppKit
import Observation
import macUSBCore

@MainActor
@Observable
final class AppViewModel {
    // Navigation
    var showWelcome: Bool = true
    var showSponsorModal: Bool = false
    var showPrivacyModal: Bool = false
    var availableUpdate: AppReleaseInfo?
    var currentStep: WizardStep = .selectInstaller

    // Step 1: Installers
    var installers: [InstallerApp] = []
    var selectedInstaller: InstallerApp?
    var isScanningInstallers = false
    var installerErrorMessage: String?
    var installerPendingDelete: InstallerApp?
    var insufficientSpaceInfo: InsufficientSpaceInfo?

    // Download Sheet
    var showDownloadSheet = false
    var availableInstallers: [AvailableInstaller] = []
    var isLoadingAvailable = false
    var isDownloading = false
    var downloadProgress: Double?
    var downloadStatusText = ""
    var downloadErrorMessage: String?
    var downloadedPackageURL: URL?
    var downloadingVersion: String?
    var downloadDirectory: URL = AppViewModel.loadSavedDownloadDirectory()
    var mountedVolumes: [ConnectedVolume] = []

    private static let downloadDirDefaultsKey = "macUSB.downloadDirectory"
    private static let extraDirsDefaultsKey = "macUSB.extraInstallerDirectories"
    private static let defaultApplicationsDir = URL(fileURLWithPath: "/Applications", isDirectory: true)

    private var savedExtraDirectories: [URL] {
        (UserDefaults.standard.stringArray(forKey: Self.extraDirsDefaultsKey) ?? [])
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func rememberInstallerDirectory(_ dirURL: URL) {
        let path = dirURL.standardizedFileURL.path
        var current = UserDefaults.standard.stringArray(forKey: Self.extraDirsDefaultsKey) ?? []
        if !current.contains(path) {
            current.append(path)
            UserDefaults.standard.set(current, forKey: Self.extraDirsDefaultsKey)
        }
    }

    var isCustomDownloadDirectory: Bool {
        downloadDirectory.standardizedFileURL.path != Self.defaultApplicationsDir.standardizedFileURL.path
    }

    var downloadDirectoryFreeSpaceText: String {
        guard let bytes = InstallerDownloader.availableSpaceBytes(at: downloadDirectory) else {
            return "확인 불가"
        }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    var applicationsFreeSpaceText: String {
        guard let bytes = InstallerDownloader.availableSpaceBytes(at: Self.defaultApplicationsDir) else {
            return "확인 불가"
        }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private static func loadSavedDownloadDirectory() -> URL {
        if let saved = UserDefaults.standard.string(forKey: downloadDirDefaultsKey),
           !saved.isEmpty {
            let url = URL(fileURLWithPath: saved, isDirectory: true)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return defaultApplicationsDir
    }

    // Step 2: Disks
    var disks: [TargetDisk] = []
    var selectedDisk: TargetDisk?
    var isScanningDisks = false
    var diskStepStatusMessage: String?
    var diskStepStatusIsError = false
    var ejectingDiskID: String?
    private var diskStatusDismissTask: Task<Void, Never>?

    // Step 3: Confirmation & Creation
    var eraseConfirmed = false
    var showTerminalConfirmSheet = false
    var creationPhase: CreationPhase = .idle
    var logLines: [String] = []
    var showLog = false
    var elapsedSeconds: Int = 0
    var ejectMessage: String?
    var isDiskEjected: Bool = false
    var isEjectingDisk: Bool = false
    var targetDiskUsedBytes: Int64 = 0
    var targetDiskTotalBytes: Int64 = 0
    var writeSpeedBytesPerSecond: Double = 0
    var latestLogLine: String = ""
    private var copyingStageStartTime: Date?

    /// Smooth display value that avoids showing preallocated `SharedSupport.dmg` space as 100% written at 0%.
    private var displayedTargetDiskUsedBytes: Int64 {
        switch creationPhase {
        case .copyingInstaller(let pct):
            let target = targetDiskUsedBytes > 0 ? targetDiskUsedBytes : (selectedInstaller?.sizeBytes ?? 0)
            return Int64(Double(target) * min(max(pct, 0), 1))
        case .erasing:
            return 0
        default:
            return targetDiskUsedBytes
        }
    }

    var targetDiskFillRatio: Double {
        let total = targetDiskTotalBytes > 0 ? targetDiskTotalBytes : (selectedDisk?.totalSizeBytes ?? 0)
        guard total > 0 else { return 0 }
        return min(max(Double(displayedTargetDiskUsedBytes) / Double(total), 0), 1)
    }

    var targetDiskFillText: String {
        let total = targetDiskTotalBytes > 0 ? targetDiskTotalBytes : (selectedDisk?.totalSizeBytes ?? 0)
        let usedStr = ByteCountFormatter.string(fromByteCount: displayedTargetDiskUsedBytes, countStyle: .file)
        let totalStr = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
        return "\(usedStr) / \(totalStr)"
    }

    var writeSpeedText: String {
        // Use real stage-progress average speed during copying so preallocated files never drop to "측정 중..."
        if case .copyingInstaller(let pct) = creationPhase,
           pct >= 0.05,
           let installer = selectedInstaller,
           installer.sizeBytes > 0,
           let start = copyingStageStartTime {
            let elapsed = Date().timeIntervalSince(start)
            if elapsed > 1 {
                let avgSpeed = (Double(installer.sizeBytes) * pct) / elapsed
                if avgSpeed >= 100_000 {
                    return String(format: "%.1f MB/s", avgSpeed / 1_000_000.0)
                }
            }
        }
        guard writeSpeedBytesPerSecond >= 512_000 else { return "측정 중..." }
        let mbps = writeSpeedBytesPerSecond / 1_000_000.0
        return String(format: "%.1f MB/s", mbps)
    }

    var estimatedRemainingText: String {
        // Prefer stage-progress-based ETA when copyingInstaller has real % progress
        if case .copyingInstaller(let pct) = creationPhase,
           pct >= 0.05, pct < 1.0,
           let start = copyingStageStartTime {
            let elapsed = Date().timeIntervalSince(start)
            if elapsed > 1 {
                let remaining = max(0, elapsed * (1.0 - pct) / pct)
                let clamped = min(Int(remaining), 60 * 180)
                let min = clamped / 60
                let sec = clamped % 60
                return min > 0 ? "약 \(min)분 \(sec)초" : "약 \(sec)초"
            }
        }
        guard let installer = selectedInstaller,
              installer.sizeBytes > 0,
              writeSpeedBytesPerSecond >= 1_000_000 else {
            return "계산 중..."
        }
        let remainingBytes = max(0, installer.sizeBytes - targetDiskUsedBytes)
        if remainingBytes == 0 { return "거의 완료" }
        let seconds = Int(Double(remainingBytes) / writeSpeedBytesPerSecond)
        let clamped = min(seconds, 60 * 180)
        let min = clamped / 60
        let sec = clamped % 60
        if min > 0 {
            return "약 \(min)분 \(sec)초"
        }
        return "약 \(sec)초"
    }

    private let scanner = InstallerScanner()
    private let downloader = InstallerDownloader()
    private let diskManager = DiskManager()
    private let parser = CreateMediaParser()
    private let runner = PrivilegedRunner()
    private let sleepPreventer = SleepPreventer()
    private let updateChecker = UpdateChecker()
    private var hasCheckedForUpdate = false
    private var timerTask: Task<Void, Never>?
    private var diskMonitorTask: Task<Void, Never>?
    private var downloadTask: Task<Void, Never>?

    var canGoNext: Bool {
        switch currentStep {
        case .selectInstaller:
            return selectedInstaller?.isReadyForUSB == true
        case .selectDisk:
            guard let disk = selectedDisk else { return false }
            return disk.eligibility(for: selectedInstaller).isSelectable
        case .confirmAndCreate:
            return false
        }
    }

    var canStartCreation: Bool {
        guard let installer = selectedInstaller,
              let disk = selectedDisk,
              !creationPhase.isRunning,
              eraseConfirmed else {
            return false
        }
        return disk.eligibility(for: installer).isSelectable && disk.preferredMountPoint != nil
    }

    func checkForAppUpdateIfNeeded() async {
        guard !hasCheckedForUpdate else { return }
        hasCheckedForUpdate = true
        if let update = await updateChecker.checkForUpdate() {
            withAnimation(.easeInOut(duration: 0.2)) {
                availableUpdate = update
            }
        }
    }

    func openUpdateAndQuit(_ release: AppReleaseInfo) {
        NSWorkspace.shared.open(release.releaseURL)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            NSApplication.shared.terminate(nil)
        }
    }

    func refreshAll() async {
        // Clean up any leftover `.pkg.part` files from crashes or force-quits
        _ = InstallerDownloader.cleanupPartialDownloads(in: Self.defaultApplicationsDir)
        if isCustomDownloadDirectory {
            _ = InstallerDownloader.cleanupPartialDownloads(in: downloadDirectory)
        }
        await refreshInstallers()
        await refreshDisks()
        await checkForAppUpdateIfNeeded()
    }

    func deleteInstaller(_ app: InstallerApp) {
        installerPendingDelete = nil
        Task { [weak self] in
            guard let self else { return }
            if app.kind == .appBundle {
                await self.detachMountedImages(inside: app.url)
            }
            do {
                try FileManager.default.trashItem(at: app.url, resultingItemURL: nil)
                self.finishDeletingInstaller(app)
            } catch {
                // Apps installed via InstallAssistant.pkg in /Applications are root-owned;
                // fall back to an authenticated removal prompt.
                do {
                    try await self.deleteWithAdminPrivileges(url: app.url)
                    self.finishDeletingInstaller(app)
                } catch PrivilegedRunnerError.userCancelled {
                    // User cancelled admin auth; leave list untouched.
                } catch {
                    self.installerErrorMessage = "삭제 실패: \(error.localizedDescription)"
                }
            }
        }
    }

    /// Detaches any mounted disk images backed by files inside `appURL` (e.g. `SharedSupport.dmg`)
    /// so macOS releases disk space immediately when the installer app is deleted.
    private func detachMountedImages(inside appURL: URL) async {
        let prefix = appURL.standardizedFileURL.path
        await Task.detached(priority: .userInitiated) {
            let info = Process()
            info.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
            info.arguments = ["info", "-plist"]
            let pipe = Pipe()
            info.standardOutput = pipe
            info.standardError = Pipe()
            do {
                try info.run()
                info.waitUntilExit()
                guard info.terminationStatus == 0 else { return }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                      let images = plist["images"] as? [[String: Any]] else { return }

                for image in images {
                    guard let imagePath = image["image-path"] as? String else { continue }
                    let standardized = URL(fileURLWithPath: imagePath).standardizedFileURL.path
                    guard standardized.hasPrefix(prefix) else { continue }
                    guard let entities = image["system-entities"] as? [[String: Any]] else { continue }
                    if let devEntry = entities.compactMap({ $0["dev-entry"] as? String }).first {
                        let eject = Process()
                        eject.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
                        eject.arguments = ["eject", devEntry]
                        eject.standardOutput = Pipe()
                        eject.standardError = Pipe()
                        try? eject.run()
                        eject.waitUntilExit()
                    }
                }
            } catch {
                // Best-effort cleanup
            }
        }.value
    }

    private func finishDeletingInstaller(_ app: InstallerApp) {
        if selectedInstaller?.id == app.id {
            selectedInstaller = nil
        }
        installers.removeAll { $0.id == app.id }
        if selectedInstaller == nil {
            selectedInstaller = installers.first(where: { $0.isReadyForUSB }) ?? installers.first
        }
        installerErrorMessage = nil
    }

    private func deleteWithAdminPrivileges(url: URL) async throws {
        let name = url.lastPathComponent
        let allowed = name.localizedCaseInsensitiveContains("Install macOS")
            || name.localizedCaseInsensitiveContains("Install OS X")
            || name.localizedCaseInsensitiveContains("InstallAssistant")
        guard allowed else {
            throw PrivilegedRunnerError.executionFailed(code: -1, message: "안전 검증 실패: macOS 설치 파일만 관리자 권한으로 삭제할 수 있습니다.")
        }

        let cmd = "rm -rf \(CreateMediaParser.shellQuote(url.path))"
        let escaped = cmd
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with administrator privileges"

        try await Task.detached(priority: .userInitiated) {
            var errorDict: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&errorDict)
            if let errorDict {
                let code = (errorDict[NSAppleScript.errorNumber] as? Int) ?? -1
                if code == -128 {
                    throw PrivilegedRunnerError.userCancelled
                }
                let msg = (errorDict[NSAppleScript.errorMessage] as? String) ?? "삭제 권한 오류"
                throw PrivilegedRunnerError.executionFailed(code: code, message: msg)
            }
        }.value
    }

    func openInstallerPackage(_ app: InstallerApp) {
        let targetURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        if let availBytes = availableDiskBytes(at: targetURL) {
            let baseSize = app.sizeBytes > 0 ? app.sizeBytes : 15_000_000_000
            let requiredBytes = max(baseSize + 4_000_000_000, Int64(Double(baseSize) * 1.15))
            if availBytes < requiredBytes {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let volumes = await self.diskManager.listMountedVolumes()
                    let rootVolume = volumes.first(where: { $0.url.standardizedFileURL.path == "/" })
                    self.insufficientSpaceInfo = InsufficientSpaceInfo(
                        packageURL: app.url,
                        volume: rootVolume,
                        targetPath: "/Applications",
                        availableBytes: availBytes,
                        requiredBytes: requiredBytes
                    )
                }
                return
            }
        }
        NSWorkspace.shared.open(app.url)
    }

    private func availableDiskBytes(at url: URL) -> Int64? {
        let keys: Set<URLResourceKey> = [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
        if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
            return important
        }
        if let regular = values.volumeAvailableCapacity {
            return Int64(regular)
        }
        return nil
    }

    func revealInstallerInFinder(_ app: InstallerApp) {
        NSWorkspace.shared.activateFileViewerSelecting([app.url])
    }

    func refreshInstallers() async {
        isScanningInstallers = true
        installerErrorMessage = nil
        var extras = savedExtraDirectories
        if isCustomDownloadDirectory {
            extras.append(downloadDirectory)
        }
        let found = await scanner.scanDefaultLocations(extraDirectories: extras)
        installers = found
        if let current = selectedInstaller, !found.contains(where: { $0.id == current.id }) {
            // Keep manually added installer only if it still exists and is valid on disk
            if FileManager.default.fileExists(atPath: current.url.path),
               scanner.validateInstaller(at: current.url) != nil || scanner.parsePackageInstaller(at: current.url) != nil {
                installers.insert(current, at: 0)
            } else {
                selectedInstaller = found.first(where: { $0.isReadyForUSB }) ?? found.first
            }
        } else if selectedInstaller == nil {
            selectedInstaller = found.first(where: { $0.isReadyForUSB }) ?? found.first
        } else if selectedInstaller?.isReadyForUSB == false,
                  let readyApp = found.first(where: { $0.isReadyForUSB }) {
            // Auto-select the newly installed .app so "다음: 디스크 선택" activates immediately
            selectedInstaller = readyApp
        }
        isScanningInstallers = false
    }

    func addInstallerManually() {
        let panel = NSOpenPanel()
        panel.title = "macOS 설치 앱 선택"
        panel.message = "'Install macOS *.app' 파일을 선택하세요."
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")

        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let app = scanner.validateInstaller(at: url) {
            rememberInstallerDirectory(url.deletingLastPathComponent())
            if !installers.contains(where: { $0.id == app.id }) {
                installers.insert(app, at: 0)
            }
            selectedInstaller = app
            installerErrorMessage = nil
        } else {
            installerErrorMessage = "유효한 macOS 설치 앱이 아닙니다. ('Contents/Resources/createinstallmedia' 및 'Contents/SharedSupport/SharedSupport.dmg' 필요)"
        }
    }

    func loadAvailableInstallers() async {
        isLoadingAvailable = true
        downloadErrorMessage = nil
        await refreshMountedVolumes()
        do {
            availableInstallers = try await downloader.listAvailableInstallers()
        } catch {
            downloadErrorMessage = error.localizedDescription
        }
        isLoadingAvailable = false
    }

    func refreshMountedVolumes() async {
        mountedVolumes = await diskManager.listMountedVolumes()
    }

    func selectVolumeAsDownloadDirectory(_ volume: ConnectedVolume) {
        downloadDirectory = volume.suggestedDownloadDirectory
        if isCustomDownloadDirectory {
            UserDefaults.standard.set(downloadDirectory.path, forKey: Self.downloadDirDefaultsKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.downloadDirDefaultsKey)
        }
        downloadErrorMessage = nil
    }

    func chooseDownloadDirectory() {
        let panel = NSOpenPanel()
        panel.title = "설치 파일 저장 폴더 선택"
        panel.message = "다운로드한 macOS 설치 파일을 저장할 폴더를 선택하세요."
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = downloadDirectory

        guard panel.runModal() == .OK, let url = panel.url else { return }
        downloadDirectory = url
        UserDefaults.standard.set(url.path, forKey: Self.downloadDirDefaultsKey)
        downloadErrorMessage = nil
    }

    func resetDownloadDirectory() {
        downloadDirectory = Self.defaultApplicationsDir
        UserDefaults.standard.removeObject(forKey: Self.downloadDirDefaultsKey)
        downloadErrorMessage = nil
    }

    func downloadInstaller(_ item: AvailableInstaller) {
        guard !isDownloading else { return }
        isDownloading = true
        downloadingVersion = item.version
        downloadProgress = 0
        downloadStatusText = "Apple 서버에 연결 중..."
        downloadErrorMessage = nil
        downloadedPackageURL = nil

        downloadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await self.downloader.downloadInstaller(
                    item: item,
                    destinationDirectory: self.downloadDirectory
                ) { [weak self] progress, status in
                    Task { @MainActor in
                        if let progress {
                            self?.downloadProgress = min(max(progress, 0), 1)
                        }
                        self?.downloadStatusText = status
                    }
                }
                switch result {
                case .installerApp(let savedURL):
                    if let savedURL, let validated = self.scanner.validateInstaller(at: savedURL) {
                        self.selectedInstaller = validated
                    }
                    self.downloadStatusText = "다운로드 완료! 설치 앱 목록을 새로고침합니다."
                    await self.refreshInstallers()
                    self.showDownloadSheet = false
                case .package(let pkgURL):
                    self.downloadedPackageURL = pkgURL
                    self.downloadProgress = 1.0
                    self.downloadStatusText = "저장 완료: \(pkgURL.lastPathComponent)"
                    await self.refreshInstallers()
                    self.showDownloadSheet = false
                }
            } catch is CancellationError {
                self.downloadStatusText = "다운로드가 취소되었습니다."
            } catch {
                self.downloadErrorMessage = error.localizedDescription
            }

            self.isDownloading = false
            self.downloadingVersion = nil
            self.downloadTask = nil
        }
    }

    func cancelDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        let removed = InstallerDownloader.cleanupPartialDownloads(in: downloadDirectory)
        isDownloading = false
        downloadingVersion = nil
        downloadProgress = nil
        downloadStatusText = removed > 0
            ? "다운로드가 취소되었으며 임시 파일 \(removed)개를 정리했습니다."
            : "다운로드가 취소되었습니다."
    }

    func cleanupActiveDownloadOnTermination() {
        downloadTask?.cancel()
        downloadTask = nil
        _ = InstallerDownloader.cleanupPartialDownloads(in: downloadDirectory)
    }

    func revealDownloadedPackage() {
        guard let url = downloadedPackageURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func refreshDisks() async {
        isScanningDisks = true
        let allExternal = await diskManager.listExternalPhysicalDisks()
        // Exclude disks 64 GB or larger for safety (e.g. external SSDs/HDDs/backups).
        let maxUSBBytes: Int64 = 64_000_000_000
        let found = allExternal.filter { $0.totalSizeBytes < maxUSBBytes }
        disks = found
        if let current = selectedDisk {
            if let updated = found.first(where: { $0.id == current.id }) {
                selectedDisk = updated
            } else {
                selectedDisk = nil
            }
        }
        if selectedDisk == nil {
            selectedDisk = found.first(where: { $0.eligibility(for: selectedInstaller).isSelectable })
        }
        isScanningDisks = false
    }

    func ejectDiskFromList(_ disk: TargetDisk) async {
        guard ejectingDiskID == nil else { return }
        ejectingDiskID = disk.id
        diskStepStatusMessage = nil
        do {
            try await diskManager.ejectDisk(
                deviceIdentifier: disk.deviceIdentifier,
                volumeURL: disk.preferredMountPoint
            )
            diskStepStatusIsError = false
            diskStepStatusMessage = "'\(disk.mediaName)' 디스크를 안전하게 추출했습니다."
            scheduleDiskStatusDismiss()
            if selectedDisk?.id == disk.id {
                selectedDisk = nil
            }
            await refreshDisks()
        } catch {
            diskStepStatusIsError = true
            diskStepStatusMessage = "추출 실패: \(error.localizedDescription)"
            scheduleDiskStatusDismiss(afterSeconds: 6)
        }
        ejectingDiskID = nil
    }

    private func scheduleDiskStatusDismiss(afterSeconds seconds: UInt64 = 4) {
        diskStatusDismissTask?.cancel()
        diskStatusDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.diskStepStatusMessage = nil
            }
        }
    }

    func requestStartCreation() {
        guard canStartCreation else { return }
        showTerminalConfirmSheet = true
    }

    func startCreation() async {
        showTerminalConfirmSheet = false
        guard let installer = selectedInstaller,
              let disk = selectedDisk,
              let volumeURL = disk.preferredMountPoint else {
            return
        }

        // Double safety check before running privileged command
        guard disk.eligibility(for: installer).isSelectable, !disk.isInternal, !disk.hasRootMount else {
            creationPhase = .failed(message: "안전 검증 실패: 선택한 디스크는 사용할 수 없습니다.")
            return
        }

        logLines = []
        elapsedSeconds = 0
        ejectMessage = nil
        isDiskEjected = false
        isEjectingDisk = false
        targetDiskUsedBytes = 0
        targetDiskTotalBytes = disk.totalSizeBytes
        writeSpeedBytesPerSecond = 0
        copyingStageStartTime = nil
        latestLogLine = "터미널에서 비밀번호 입력을 기다리는 중..."
        creationPhase = .authenticating
        appendLog("[시작] \(installer.displayName) (\(installer.version)) → \(volumeURL.path)")

        sleepPreventer.begin()
        startElapsedTimer()
        startDiskFillMonitor(initialVolumeURL: volumeURL, installerName: installer.displayName)

        do {
            let finalOutput = try await runner.runCreateInstallMedia(
                installer: installer,
                volumeURL: volumeURL
            ) { [weak self] chunk in
                Task { @MainActor in
                    self?.handleLogChunk(chunk)
                }
            }

            if !creationPhase.isCompleted {
                if let path = CreateMediaParser.extractVolumePath(from: finalOutput) {
                    creationPhase = .completed(volumeURL: URL(fileURLWithPath: path, isDirectory: true))
                } else {
                    creationPhase = .completed(volumeURL: nil)
                }
            }
            appendLog("[완료] 부팅 가능한 macOS 설치 디스크가 성공적으로 생성되었습니다.")
        } catch PrivilegedRunnerError.userCancelled {
            creationPhase = .cancelled
            appendLog("[취소] 사용자가 관리자 권한 인증을 취소했습니다.")
        } catch {
            creationPhase = .failed(message: error.localizedDescription)
            showLog = true
            appendLog("[오류] \(error.localizedDescription)")
        }

        stopElapsedTimer()
        stopDiskFillMonitor()
        sleepPreventer.end()
    }

    func ejectTargetDisk() async {
        guard let disk = selectedDisk, !isDiskEjected, !isEjectingDisk else { return }
        isEjectingDisk = true
        let completedVolumeURL: URL?
        if case .completed(let url) = creationPhase {
            completedVolumeURL = url
        } else {
            completedVolumeURL = nil
        }

        do {
            try await diskManager.ejectDisk(
                deviceIdentifier: disk.deviceIdentifier,
                volumeURL: completedVolumeURL
            )
            isDiskEjected = true
            ejectMessage = "'\(disk.mediaName)' 디스크를 안전하게 꺼냈습니다. 이제 USB를 분리해도 됩니다."
            await refreshDisks()
        } catch {
            ejectMessage = "꺼내기 실패: \(error.localizedDescription)"
        }
        isEjectingDisk = false
    }

    func copyLogsToPasteboard() {
        let joined = logLines.joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(joined, forType: .string)
    }

    func resetToStart() {
        creationPhase = .idle
        eraseConfirmed = false
        logLines = []
        elapsedSeconds = 0
        ejectMessage = nil
        isDiskEjected = false
        isEjectingDisk = false
        currentStep = .selectInstaller
    }

    private func handleLogChunk(_ chunk: String) {
        let lines = chunk
            .components(separatedBy: CharacterSet(charactersIn: "\r\n"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        for line in lines {
            // Strip basic ANSI/control sequences produced by PTY (`script -qF`)
            let cleaned = line
                .replacingOccurrences(of: #"\u{1B}\[[0-9;]*[A-Za-z]"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { continue }
            latestLogLine = cleaned
            appendLog(cleaned)
            if let next = parser.parseLine(cleaned, currentPhase: creationPhase) {
                if case .copyingInstaller = next, copyingStageStartTime == nil {
                    copyingStageStartTime = Date()
                }
                creationPhase = next
            }
        }
    }

    private func appendLog(_ line: String) {
        logLines.append(line)
        if logLines.count > 1000 {
            logLines.removeFirst(logLines.count - 1000)
        }
    }

    private func startElapsedTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { break }
                self?.elapsedSeconds += 1
            }
        }
    }

    private func stopElapsedTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    private func startDiskFillMonitor(initialVolumeURL: URL, installerName: String) {
        diskMonitorTask?.cancel()
        diskMonitorTask = Task { [weak self] in
            let fm = FileManager.default
            let keys: Set<URLResourceKey> = [
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey
            ]
            var previousUsed: Int64?
            var previousTime: Date?
            var smoothedSpeed: Double = 0

            while !Task.isCancelled {
                // During createinstallmedia the volume gets renamed to e.g. `/Volumes/Install macOS ...`
                var candidateURL = initialVolumeURL
                if !fm.fileExists(atPath: candidateURL.path) {
                    let renamed = URL(fileURLWithPath: "/Volumes/\(installerName)", isDirectory: true)
                    if fm.fileExists(atPath: renamed.path) {
                        candidateURL = renamed
                    } else if let entries = try? fm.contentsOfDirectory(
                        at: URL(fileURLWithPath: "/Volumes", isDirectory: true),
                        includingPropertiesForKeys: nil,
                        options: [.skipsHiddenFiles]
                    ), let match = entries.first(where: { $0.lastPathComponent.localizedCaseInsensitiveContains("Install macOS") }) {
                        candidateURL = match
                    }
                }

                if let values = try? candidateURL.resourceValues(forKeys: keys),
                   let total = values.volumeTotalCapacity, total > 0 {
                    let avail = values.volumeAvailableCapacity ?? Int(values.volumeAvailableCapacityForImportantUsage ?? 0)
                    let used = max(0, Int64(total) - Int64(avail))
                    let now = Date()

                    if let prevU = previousUsed, let prevT = previousTime {
                        let dt = now.timeIntervalSince(prevT)
                        let delta = used - prevU
                        if dt > 0.2 && delta >= 0 {
                            let instantSpeed = Double(delta) / dt
                            if smoothedSpeed == 0 {
                                smoothedSpeed = instantSpeed
                            } else {
                                // Exponential moving average for smooth MB/s and ETA readout
                                smoothedSpeed = smoothedSpeed * 0.65 + instantSpeed * 0.35
                            }
                            self?.writeSpeedBytesPerSecond = smoothedSpeed
                        }
                    }

                    previousUsed = used
                    previousTime = now
                    self?.targetDiskTotalBytes = Int64(total)
                    self?.targetDiskUsedBytes = used
                }

                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func stopDiskFillMonitor() {
        diskMonitorTask?.cancel()
        diskMonitorTask = nil
    }
}

private extension CreationPhase {
    var isCompleted: Bool {
        if case .completed = self { return true }
        return false
    }
}
