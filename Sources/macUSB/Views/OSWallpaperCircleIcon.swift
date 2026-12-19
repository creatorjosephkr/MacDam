import SwiftUI
import AppKit

enum OSIconAssetLoader {
    private static func imageName(for title: String, version: String) -> String? {
        let lower = title.lowercased()
        if lower.contains("golden gate") || version.hasPrefix("27") {
            return "golden_gate.png"
        }
        if lower.contains("tahoe") || version.hasPrefix("26") {
            return "tahoe.png"
        }
        if lower.contains("sequoia") || version.hasPrefix("15") {
            return "sequoia.png"
        }
        if lower.contains("sonoma") || version.hasPrefix("14") {
            return "sonoma.png"
        }
        if lower.contains("ventura") || version.hasPrefix("13") {
            return "ventura.png"
        }
        return nil
    }

    static func image(for title: String, version: String) -> NSImage? {
        guard let fileName = imageName(for: title, version: version) else { return nil }
        var candidates: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("os_icons/\(fileName)"))
        }
        let cwdURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Resources/os_icons/\(fileName)")
        candidates.append(cwdURL)

        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                return img
            }
        }
        return nil
    }
}

struct OSWallpaperCircleIcon: View {
    let title: String
    let version: String
    var size: CGFloat = 46
    var showShadow: Bool = true

    var body: some View {
        Group {
            if let nsImage = OSIconAssetLoader.image(for: title, version: version) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Color.black.opacity(0.10), lineWidth: 1)
                    )
                    .shadow(color: showShadow ? Color.black.opacity(0.12) : .clear, radius: showShadow ? 3 : 0, y: showShadow ? 1.5 : 0)
            } else {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.blue, Color.indigo],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: size, height: size)
                    Image(systemName: "apple.logo")
                        .font(.system(size: size * 0.48, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
    }
}
