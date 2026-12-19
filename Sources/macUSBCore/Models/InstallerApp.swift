import Foundation

public enum InstallerKind: Equatable, Hashable, Sendable {
    case appBundle
    case package
}

public struct InstallerApp: Identifiable, Hashable, Sendable {
    public let id: String
    public let url: URL
    public let displayName: String
    public let version: String
    public let build: String?
    public let sizeBytes: Int64
    public let createInstallMediaURL: URL?
    public let kind: InstallerKind

    public init(
        url: URL,
        displayName: String,
        version: String,
        build: String? = nil,
        sizeBytes: Int64,
        createInstallMediaURL: URL?,
        kind: InstallerKind = .appBundle
    ) {
        self.id = url.standardizedFileURL.path
        self.url = url
        self.displayName = displayName
        self.version = version
        self.build = build
        self.sizeBytes = sizeBytes
        self.createInstallMediaURL = createInstallMediaURL
        self.kind = kind
    }

    public var isReadyForUSB: Bool {
        kind == .appBundle && createInstallMediaURL != nil
    }

    /// macOS 27 (Golden Gate) and newer drop Intel Mac support.
    public var isAppleSiliconOnly: Bool {
        displayName.localizedCaseInsensitiveContains("Golden Gate") || version.hasPrefix("27")
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    /// Recommended minimum target disk capacity (installer size + 2 GB headroom, at least 16 GB).
    public var requiredDiskBytes: Int64 {
        let twoGB: Int64 = 2 * 1_000_000_000
        let sixteenGB: Int64 = 16 * 1_000_000_000
        return max(sixteenGB, sizeBytes + twoGB)
    }

    public var formattedRequiredDisk: String {
        ByteCountFormatter.string(fromByteCount: requiredDiskBytes, countStyle: .file)
    }
}

public struct AvailableInstaller: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let version: String
    public let build: String
    public let sizeBytes: Int64
    public let deferred: Bool

    public init(
        title: String,
        version: String,
        build: String,
        sizeBytes: Int64,
        deferred: Bool = false
    ) {
        self.id = "\(version)-\(build)"
        self.title = title
        self.version = version
        self.build = build
        self.sizeBytes = sizeBytes
        self.deferred = deferred
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    /// macOS 27 (Golden Gate) and newer drop Intel Mac support.
    public var isAppleSiliconOnly: Bool {
        title.localizedCaseInsensitiveContains("Golden Gate") || version.hasPrefix("27")
    }
}
