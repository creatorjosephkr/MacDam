import Foundation

public struct AppReleaseInfo: Equatable, Sendable {
    public let tagName: String
    public let version: String
    public let title: String
    public let body: String
    public let releaseURL: URL

    public init(tagName: String, version: String, title: String, body: String, releaseURL: URL) {
        self.tagName = tagName
        self.version = version
        self.title = title
        self.body = body
        self.releaseURL = releaseURL
    }
}

public struct UpdateChecker: Sendable {
    public static let defaultLatestReleaseAPIURL = URL(
        string: "https://api.github.com/repos/creatorjosephkr/MacDam/releases/latest"
    )!

    public let apiURL: URL

    public init(apiURL: URL = UpdateChecker.defaultLatestReleaseAPIURL) {
        self.apiURL = apiURL
    }

    /// Returns current app version from `Info.plist` (`CFBundleShortVersionString`).
    public static var currentAppVersion: String {
        let info = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        if let info, !info.isEmpty {
            return normalizeVersion(info)
        }
        return "1.0.0"
    }

    /// Strips a leading `v`/`V` and surrounding whitespace from a version tag (e.g. `"v1.2.0"` -> `"1.2.0"`).
    public static func normalizeVersion(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("v") || cleaned.hasPrefix("V") {
            cleaned.removeFirst()
        }
        return cleaned
    }

    /// Semantic numeric version comparison (`1.0.1` > `1.0.0`, `1.2` > `1.1.9`).
    public static func isNewerVersion(latest: String, current: String) -> Bool {
        let lParts = numericComponents(from: latest)
        let cParts = numericComponents(from: current)
        let maxCount = max(lParts.count, cParts.count)
        guard maxCount > 0 else { return false }

        for i in 0..<maxCount {
            let lVal = i < lParts.count ? lParts[i] : 0
            let cVal = i < cParts.count ? cParts[i] : 0
            if lVal != cVal {
                return lVal > cVal
            }
        }
        return false
    }

    private static func numericComponents(from raw: String) -> [Int] {
        let normalized = normalizeVersion(raw)
        let core = normalized.split(separator: "-", maxSplits: 1).first.map(String.init) ?? normalized
        return core.split(separator: ".").compactMap { Int($0) }
    }

    /// Fetches the latest GitHub release and returns it if it is newer than `currentVersion`.
    /// Returns `nil` silently if up-to-date, offline, or rate-limited.
    public func checkForUpdate(currentVersion: String = UpdateChecker.currentAppVersion) async -> AppReleaseInfo? {
        var request = URLRequest(url: apiURL)
        request.timeoutInterval = 8
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("MacDam/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tagName = json["tag_name"] as? String,
              let htmlURLString = json["html_url"] as? String,
              let releaseURL = URL(string: htmlURLString) else {
            return nil
        }

        let latestVersion = Self.normalizeVersion(tagName)
        guard Self.isNewerVersion(latest: latestVersion, current: currentVersion) else {
            return nil
        }

        let title = (json["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = (json["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        return AppReleaseInfo(
            tagName: tagName,
            version: latestVersion,
            title: (title?.isEmpty == false ? title! : tagName),
            body: body,
            releaseURL: releaseURL
        )
    }
}
