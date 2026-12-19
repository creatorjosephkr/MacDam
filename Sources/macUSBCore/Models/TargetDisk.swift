import Foundation

public struct DiskPartition: Identifiable, Hashable, Sendable {
    public let id: String
    public let deviceIdentifier: String
    public let volumeName: String?
    public let mountPoint: URL?
    public let sizeBytes: Int64
    public let content: String?

    public init(
        deviceIdentifier: String,
        volumeName: String?,
        mountPoint: URL?,
        sizeBytes: Int64,
        content: String? = nil
    ) {
        self.id = deviceIdentifier
        self.deviceIdentifier = deviceIdentifier
        self.volumeName = volumeName
        self.mountPoint = mountPoint
        self.sizeBytes = sizeBytes
        self.content = content
    }

    public var displayName: String {
        if let volumeName, !volumeName.isEmpty {
            return volumeName
        }
        return deviceIdentifier
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

public struct TargetDisk: Identifiable, Hashable, Sendable {
    public let id: String
    public let deviceIdentifier: String
    public let mediaName: String
    public let totalSizeBytes: Int64
    public let isExternal: Bool
    public let isInternal: Bool
    public let isRemovable: Bool
    public let busProtocol: String?
    public let partitions: [DiskPartition]
    public let isTimeMachineBackup: Bool

    public init(
        deviceIdentifier: String,
        mediaName: String,
        totalSizeBytes: Int64,
        isExternal: Bool,
        isInternal: Bool,
        isRemovable: Bool,
        busProtocol: String?,
        partitions: [DiskPartition],
        isTimeMachineBackup: Bool = false
    ) {
        self.id = deviceIdentifier
        self.deviceIdentifier = deviceIdentifier
        self.mediaName = mediaName
        self.totalSizeBytes = totalSizeBytes
        self.isExternal = isExternal
        self.isInternal = isInternal
        self.isRemovable = isRemovable
        self.busProtocol = busProtocol
        self.partitions = partitions
        self.isTimeMachineBackup = isTimeMachineBackup
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: totalSizeBytes, countStyle: .file)
    }

    /// Best mount point to pass to `createinstallmedia --volume`, preferring the largest mounted volume.
    public var preferredMountPoint: URL? {
        let mounted = partitions.compactMap { part -> (URL, Int64)? in
            guard let mp = part.mountPoint else { return nil }
            let path = mp.standardizedFileURL.path
            guard path != "/", !path.hasPrefix("/System") else { return nil }
            return (mp, part.sizeBytes)
        }
        return mounted.max(by: { $0.1 < $1.1 })?.0
    }

    public var hasRootMount: Bool {
        partitions.contains { part in
            guard let path = part.mountPoint?.standardizedFileURL.path else { return false }
            return path == "/" || path.hasPrefix("/System/Volumes")
        }
    }

    public var volumeSummary: String {
        let names = partitions.compactMap { $0.volumeName }.filter { !$0.isEmpty }
        if names.isEmpty { return "마운트된 볼륨 없음" }
        return names.joined(separator: ", ")
    }

    public func eligibility(for installer: InstallerApp?) -> DiskEligibility {
        if isInternal || !isExternal || hasRootMount {
            return .ineligible(reason: "내장/시스템 디스크는 안전을 위해 사용할 수 없습니다.")
        }
        if let installer, totalSizeBytes < installer.requiredDiskBytes {
            return .ineligible(
                reason: "용량이 부족합니다 (최소 \(installer.formattedRequiredDisk) 권장)."
            )
        }
        if isTimeMachineBackup {
            return .warning(reason: "Time Machine 백업 볼륨이 포함되어 있습니다. 포맷 시 백업이 삭제됩니다.")
        }
        if preferredMountPoint == nil {
            return .warning(reason: "마운트된 볼륨이 없습니다. 실행 전 Finder/디스크 유틸리티에서 볼륨을 마운트해야 합니다.")
        }
        return .eligible
    }
}

public enum DiskEligibility: Equatable, Sendable {
    case eligible
    case warning(reason: String)
    case ineligible(reason: String)

    public var isSelectable: Bool {
        switch self {
        case .eligible, .warning:
            return true
        case .ineligible:
            return false
        }
    }
}

public struct ConnectedVolume: Identifiable, Hashable, Sendable {
    public let id: String
    public let url: URL
    public let name: String
    public let totalBytes: Int64
    public let availableBytes: Int64
    public let isInternal: Bool
    public let isRemovable: Bool
    public let isLocal: Bool

    public init(
        url: URL,
        name: String,
        totalBytes: Int64,
        availableBytes: Int64,
        isInternal: Bool,
        isRemovable: Bool,
        isLocal: Bool
    ) {
        self.id = url.standardizedFileURL.path
        self.url = url
        self.name = name
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
        self.isInternal = isInternal
        self.isRemovable = isRemovable
        self.isLocal = isLocal
    }

    public var usedRatio: Double {
        guard totalBytes > 0 else { return 0 }
        let used = max(0, totalBytes - availableBytes)
        return min(max(Double(used) / Double(totalBytes), 0), 1)
    }

    public var formattedAvailable: String {
        ByteCountFormatter.string(fromByteCount: availableBytes, countStyle: .file)
    }

    public var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }

    public var iconName: String {
        if !isLocal {
            return "externaldrive.connected.to.line.below.fill"
        }
        if isInternal || url.standardizedFileURL.path == "/" {
            return "internaldrive.fill"
        }
        if isRemovable {
            return "sdcard.fill"
        }
        return "externaldrive.fill"
    }

    /// Suggested save directory on this volume (`/Applications` for the root volume).
    public var suggestedDownloadDirectory: URL {
        if url.standardizedFileURL.path == "/" {
            return URL(fileURLWithPath: "/Applications", isDirectory: true)
        }
        return url
    }
}
