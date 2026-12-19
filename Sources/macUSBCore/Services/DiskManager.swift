import Foundation

public struct DiskManager: Sendable {
    public init() {}

    /// Lists only external physical disks using `diskutil list -plist external physical`.
    public func listExternalPhysicalDisks() async -> [TargetDisk] {
        await Task.detached(priority: .userInitiated) {
            guard let plistData = self.runDiskutil(arguments: ["list", "-plist", "external", "physical"]),
                  let parsed = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
                  let allDisks = parsed["AllDisksAndPartitions"] as? [[String: Any]] else {
                return []
            }

            var results: [TargetDisk] = []
            for entry in allDisks {
                guard let deviceId = entry["DeviceIdentifier"] as? String else { continue }
                guard let info = self.fetchDiskInfo(deviceIdentifier: deviceId) else { continue }

                let isInternal = (info["Internal"] as? Bool) ?? true
                let isRemovable = (info["RemovableMedia"] as? Bool) ?? false
                let mediaName = (info["MediaName"] as? String)
                    ?? (info["IORegistryEntryName"] as? String)
                    ?? deviceId
                let busProtocol = info["BusProtocol"] as? String
                let totalSize = (entry["Size"] as? NSNumber)?.int64Value
                    ?? (info["TotalSize"] as? NSNumber)?.int64Value
                    ?? 0

                // Extra safety: never include internal disks even if diskutil returned one.
                if isInternal { continue }

                let rawPartitions = (entry["Partitions"] as? [[String: Any]]) ?? []
                let apfsVolumes = ((entry["APFSVolumes"] as? [[String: Any]]) ?? [])
                var partitions: [DiskPartition] = []
                var isTimeMachine = false

                for part in rawPartitions {
                    if let p = Self.parsePartition(part) {
                        partitions.append(p)
                        if Self.looksLikeTimeMachine(mountPoint: p.mountPoint) {
                            isTimeMachine = true
                        }
                    }
                }
                for vol in apfsVolumes {
                    if let p = Self.parsePartition(vol) {
                        partitions.append(p)
                        if Self.looksLikeTimeMachine(mountPoint: p.mountPoint) {
                            isTimeMachine = true
                        }
                    }
                }

                let disk = TargetDisk(
                    deviceIdentifier: deviceId,
                    mediaName: mediaName.trimmingCharacters(in: .whitespaces),
                    totalSizeBytes: totalSize,
                    isExternal: !isInternal,
                    isInternal: isInternal,
                    isRemovable: isRemovable,
                    busProtocol: busProtocol,
                    partitions: partitions,
                    isTimeMachineBackup: isTimeMachine
                )

                if !disk.hasRootMount {
                    results.append(disk)
                }
            }

            return results.sorted { $0.deviceIdentifier < $1.deviceIdentifier }
        }.value
    }

    public func listMountedVolumes() async -> [ConnectedVolume] {
        await Task.detached(priority: .userInitiated) {
            let keys: [URLResourceKey] = [
                .volumeNameKey,
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeIsInternalKey,
                .volumeIsRemovableKey,
                .volumeIsLocalKey,
                .volumeIsBrowsableKey
            ]
            guard let urls = FileManager.default.mountedVolumeURLs(
                includingResourceValuesForKeys: keys,
                options: [.skipHiddenVolumes]
            ) else {
                return []
            }

            var volumes: [ConnectedVolume] = []
            for url in urls {
                let path = url.standardizedFileURL.path
                guard !path.hasPrefix("/System/Volumes") else { continue }
                guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
                if values.volumeIsBrowsable == false && path != "/" { continue }

                let name = values.volumeName ?? url.lastPathComponent
                let total = Int64(values.volumeTotalCapacity ?? 0)
                let avail: Int64
                if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
                    avail = important
                } else {
                    avail = Int64(values.volumeAvailableCapacity ?? 0)
                }
                guard total > 0 else { continue }

                volumes.append(ConnectedVolume(
                    url: url,
                    name: name.isEmpty ? "Macintosh HD" : name,
                    totalBytes: total,
                    availableBytes: avail,
                    isInternal: values.volumeIsInternal ?? (path == "/"),
                    isRemovable: values.volumeIsRemovable ?? false,
                    isLocal: values.volumeIsLocal ?? true
                ))
            }

            return volumes.sorted {
                if $0.url.standardizedFileURL.path == "/" { return true }
                if $1.url.standardizedFileURL.path == "/" { return false }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        }.value
    }

    /// Safely flushes writes, unmounts all volumes on the whole physical disk, and ejects it.
    /// If `volumeURL` is provided, resolves the current parent whole disk in case `createinstallmedia`
    /// reassigned the BSD disk identifier during formatting.
    public func ejectDisk(deviceIdentifier: String, volumeURL: URL? = nil) async throws {
        try await Task.detached(priority: .userInitiated) {
            // 1. Flush filesystem write buffers first.
            Self.runCommand(executable: "/bin/sync", arguments: [])

            // 2. Determine the exact whole-disk identifier to eject (e.g. "disk4").
            var targetWholeDisk = Self.wholeDiskIdentifier(from: deviceIdentifier)
            if let volumeURL,
               let infoData = self.runDiskutil(arguments: ["info", "-plist", volumeURL.path]),
               let dict = try? PropertyListSerialization.propertyList(from: infoData, format: nil) as? [String: Any],
               let parent = (dict["ParentWholeDisk"] as? String) ?? (dict["DeviceIdentifier"] as? String) {
                targetWholeDisk = Self.wholeDiskIdentifier(from: parent)
            }

            // 3. Unmount all volumes on the disk first (helps Spotlight/Finder release cleanly).
            let unmountResult = Self.runCommand(
                executable: "/usr/sbin/diskutil",
                arguments: ["unmountDisk", targetWholeDisk]
            )
            if unmountResult.status != 0 {
                // Retry once after a short delay in case a background process just finished.
                Thread.sleep(forTimeInterval: 0.6)
                let retryUnmount = Self.runCommand(
                    executable: "/usr/sbin/diskutil",
                    arguments: ["unmountDisk", targetWholeDisk]
                )
                if retryUnmount.status != 0 {
                    let msg = retryUnmount.output.trimmingCharacters(in: .whitespacesAndNewlines)
                    throw NSError(
                        domain: "DiskManager",
                        code: Int(retryUnmount.status),
                        userInfo: [NSLocalizedDescriptionKey: msg.isEmpty ? "볼륨 마운트 해제에 실패했습니다. Finder 창이나 사용 중인 앱을 닫고 다시 시도해 주세요." : msg]
                    )
                }
            }

            // 4. Eject the whole physical disk.
            let ejectResult = Self.runCommand(
                executable: "/usr/sbin/diskutil",
                arguments: ["eject", targetWholeDisk]
            )
            if ejectResult.status != 0 {
                let msg = ejectResult.output.trimmingCharacters(in: .whitespacesAndNewlines)
                throw NSError(
                    domain: "DiskManager",
                    code: Int(ejectResult.status),
                    userInfo: [NSLocalizedDescriptionKey: msg.isEmpty ? "디스크 꺼내기에 실패했습니다." : msg]
                )
            }

            // 5. Wait briefly and verify no partition of that disk remains mounted.
            Thread.sleep(forTimeInterval: 0.5)
            if let volumeURL, FileManager.default.fileExists(atPath: volumeURL.path) {
                throw NSError(
                    domain: "DiskManager",
                    code: -2,
                    userInfo: [NSLocalizedDescriptionKey: "디스크가 아직 마운트되어 있습니다. Finder에서 추출을 확인한 뒤 분리해 주세요."]
                )
            }
        }.value
    }

    private static func wholeDiskIdentifier(from deviceIdentifier: String) -> String {
        // Converts "disk4s1" -> "disk4" while keeping "disk4" as "disk4".
        if let range = deviceIdentifier.range(of: #"^disk\d+"#, options: .regularExpression) {
            return String(deviceIdentifier[range])
        }
        return deviceIdentifier
    }

    @discardableResult
    private static func runCommand(executable: String, arguments: [String]) -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let text = String(data: data, encoding: .utf8) ?? ""
            return (process.terminationStatus, text)
        } catch {
            return (-1, error.localizedDescription)
        }
    }

    private func fetchDiskInfo(deviceIdentifier: String) -> [String: Any]? {
        guard let data = runDiskutil(arguments: ["info", "-plist", deviceIdentifier]),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            return nil
        }
        return dict
    }

    private func runDiskutil(arguments: [String]) -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return pipe.fileHandleForReading.readDataToEndOfFile()
        } catch {
            return nil
        }
    }

    private static func parsePartition(_ dict: [String: Any]) -> DiskPartition? {
        guard let deviceId = dict["DeviceIdentifier"] as? String else { return nil }
        let volumeName = dict["VolumeName"] as? String
        let mountPath = dict["MountPoint"] as? String
        let mountURL = mountPath.flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
        let size = (dict["Size"] as? NSNumber)?.int64Value ?? 0
        let content = dict["Content"] as? String
        return DiskPartition(
            deviceIdentifier: deviceId,
            volumeName: volumeName,
            mountPoint: mountURL,
            sizeBytes: size,
            content: content
        )
    }

    private static func looksLikeTimeMachine(mountPoint: URL?) -> Bool {
        guard let mountPoint else { return false }
        let fm = FileManager.default
        let legacyBackup = mountPoint.appendingPathComponent("Backups.backupdb")
        let modernBackup = mountPoint.appendingPathComponent("backup_manifest.plist")
        return fm.fileExists(atPath: legacyBackup.path) || fm.fileExists(atPath: modernBackup.path)
    }
}
