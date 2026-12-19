import Foundation

public struct CreateMediaParser: Sendable {
    public init() {}

    /// Parses a single stdout/stderr line from `createinstallmedia` into an updated phase if recognized.
    public func parseLine(_ line: String, currentPhase: CreationPhase) -> CreationPhase? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let lower = trimmed.lowercased()

        if lower.contains("erasing disk:") {
            let pct = Self.extractLastPercent(from: trimmed) ?? 0
            return .erasing(progress: pct)
        }
        if lower.contains("copying essential files") {
            return .copyingEssentialFiles
        }
        if lower.contains("making disk bootable") {
            return .makingBootable
        }
        if lower.contains("copying to disk:") {
            let pct = Self.extractLastPercent(from: trimmed) ?? 0
            return .copyingInstaller(progress: pct)
        }
        if lower.contains("install media now available at") {
            if let path = Self.extractVolumePath(from: trimmed) {
                return .completed(volumeURL: URL(fileURLWithPath: path, isDirectory: true))
            }
            return .completed(volumeURL: nil)
        }
        if lower.contains("copying installer") && !currentPhase.isRunning {
            return .copyingInstaller(progress: 0)
        }
        // Handle flushed PTY chunks like "10%..." / "20%..." / "30%..." that arrive without the stage prefix.
        if let pct = Self.extractLastPercent(from: trimmed) {
            switch currentPhase {
            case .erasing(let prev):
                return .erasing(progress: max(prev, pct))
            case .copyingInstaller(let prev):
                return .copyingInstaller(progress: max(prev, pct))
            default:
                break
            }
        }
        return nil
    }

    /// Extracts the last percentage token (e.g. `Erasing disk: 0%... 10%... 20%...` -> `0.20`).
    public static func extractLastPercent(from line: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: #"(\d+(?:\.\d+)?)%"#) else {
            return nil
        }
        let range = NSRange(line.startIndex..., in: line)
        let matches = regex.matches(in: line, range: range)
        guard let last = matches.last,
              let numRange = Range(last.range(at: 1), in: line),
              let value = Double(line[numRange]) else {
            return nil
        }
        return min(max(value / 100.0, 0), 1)
    }

    /// Extracts `/Volumes/...` from `Install media now available at "/Volumes/Install macOS Sequoia"`.
    public static func extractVolumePath(from line: String) -> String? {
        if let start = line.firstIndex(of: "\""),
           let end = line.lastIndex(of: "\""),
           start < end {
            return String(line[line.index(after: start)..<end])
        }
        if let range = line.range(of: "/Volumes/") {
            return String(line[range.lowerBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    /// Escapes a string for safe single-quoted POSIX shell usage.
    public static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    /// Builds the exact `createinstallmedia` command string.
    public static func buildCommand(
        createInstallMediaPath: String,
        volumePath: String,
        logFilePath: String? = nil
    ) -> String {
        var cleanVolume = volumePath
        while cleanVolume.count > 1 && cleanVolume.hasSuffix("/") {
            cleanVolume.removeLast()
        }
        let base = "\(shellQuote(createInstallMediaPath)) --volume \(shellQuote(cleanVolume)) --nointeraction"
        if let logFilePath {
            return "\(base) > \(shellQuote(logFilePath)) 2>&1"
        }
        return base
    }
}
