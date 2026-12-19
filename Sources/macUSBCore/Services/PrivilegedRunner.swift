import Foundation
import AppKit

public enum PrivilegedRunnerError: LocalizedError, Sendable {
    case userCancelled
    case missingCreateInstallMedia
    case executionFailed(code: Int, message: String)

    public var errorDescription: String? {
        switch self {
        case .userCancelled:
            return "관리자 인증 또는 작업이 취소되었습니다."
        case .missingCreateInstallMedia:
            return "선택한 항목은 '.app' 설치 번들이 아닙니다. 먼저 InstallAssistant.pkg를 설치해 'Install macOS *.app'으로 변환하세요."
        case .executionFailed(let code, let message):
            return "명령 실행 실패 (코드 \(code)): \(message)"
        }
    }
}

public struct PrivilegedRunner: Sendable {
    public init() {}

    /// Runs `createinstallmedia` through `Terminal.app` with `sudo` so macOS grants proper
    /// removable-volume / Full Disk Access TCC rights even for ad-hoc signed app bundles,
    /// while streaming live output back into `macUSB` via a temporary log file.
    public func runCreateInstallMedia(
        installer: InstallerApp,
        volumeURL: URL,
        onLogChunk: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        guard let toolURL = installer.createInstallMediaURL else {
            throw PrivilegedRunnerError.missingCreateInstallMedia
        }

        let token = UUID().uuidString
        let tempDir = FileManager.default.temporaryDirectory
        let logURL = tempDir.appendingPathComponent("macusb-\(token).log")
        let exitCodeURL = tempDir.appendingPathComponent("macusb-\(token).exit")
        let scriptURL = tempDir.appendingPathComponent("macusb-\(token).sh")

        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        defer {
            try? FileManager.default.removeItem(at: scriptURL)
            try? FileManager.default.removeItem(at: exitCodeURL)
            try? FileManager.default.removeItem(at: logURL)
        }

        let cmd = CreateMediaParser.buildCommand(
            createInstallMediaPath: toolURL.path,
            volumePath: volumeURL.path
        )

        let scriptBody = """
        #!/usr/bin/env bash
        echo "=================================================="
        echo " macUSB — 부팅 가능한 macOS 설치 디스크 생성"
        echo "=================================================="
        echo "관리자 비밀번호를 입력하면 생성이 시작됩니다."
        echo "(진행 상태는 macUSB 창에도 실시간으로 표시됩니다.)"
        echo ""
        # Use `script -qF` so createinstallmedia gets a real PTY and flushes progress immediately.
        script -qF \(CreateMediaParser.shellQuote(logURL.path)) sudo \(cmd)
        STATUS=$?
        echo "$STATUS" > \(CreateMediaParser.shellQuote(exitCodeURL.path))
        echo ""
        if [ "$STATUS" -eq 0 ]; then
          echo "✅ 완료되었습니다! 이 창은 닫아도 됩니다."
        else
          echo "❌ 오류가 발생했습니다 (종료 코드: $STATUS)."
        fi
        """

        try scriptBody.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let shellInvoke = "bash \(CreateMediaParser.shellQuote(scriptURL.path))"
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let appleScriptSource = """
        set wasRunning to application "Terminal" is running
        tell application "Terminal"
            if not wasRunning then
                launch
                delay 0.35
                if (count of windows) > 0 then
                    set newTab to do script "\(shellInvoke)" in window 1
                else
                    set newTab to do script "\(shellInvoke)"
                end if
            else
                set newTab to do script "\(shellInvoke)"
            end if
            activate
            return id of (first window whose tabs contains newTab)
        end tell
        """

        let stopFlag = ManagedFlag()
        let tailTask = Task.detached(priority: .utility) {
            var offset: UInt64 = 0
            while !stopFlag.value {
                if let handle = try? FileHandle(forReadingFrom: logURL) {
                    try? handle.seek(toOffset: offset)
                    let data = handle.readDataToEndOfFile()
                    try? handle.close()
                    if !data.isEmpty {
                        offset += UInt64(data.count)
                        if let text = String(data: data, encoding: .utf8) {
                            onLogChunk(text)
                        }
                    }
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            if let handle = try? FileHandle(forReadingFrom: logURL) {
                try? handle.seek(toOffset: offset)
                let data = handle.readDataToEndOfFile()
                try? handle.close()
                if !data.isEmpty, let text = String(data: data, encoding: .utf8) {
                    onLogChunk(text)
                }
            }
        }

        // Launch Terminal script and capture its window ID so we can close it automatically on success.
        let launchedWindowID: Int?
        do {
            launchedWindowID = try await Task.detached(priority: .userInitiated) {
                var errorDict: NSDictionary?
                let script = NSAppleScript(source: appleScriptSource)
                let descriptor = script?.executeAndReturnError(&errorDict)
                if let errorDict {
                    let code = (errorDict[NSAppleScript.errorNumber] as? Int) ?? -1
                    if code == -128 {
                        throw PrivilegedRunnerError.userCancelled
                    }
                    let msg = (errorDict[NSAppleScript.errorMessage] as? String)
                        ?? (errorDict[NSAppleScript.errorBriefMessage] as? String)
                        ?? "터미널 실행 오류"
                    throw PrivilegedRunnerError.executionFailed(code: code, message: msg)
                }
                if let intVal = descriptor?.int32Value, intVal > 0 {
                    return Int(intVal)
                }
                return nil
            }.value
        } catch {
            stopFlag.value = true
            await tailTask.value
            throw error
        }

        // Wait until the Terminal script writes its exit code file
        let exitCode: Int = await Task.detached(priority: .utility) {
            while !FileManager.default.fileExists(atPath: exitCodeURL.path) {
                if Task.isCancelled {
                    return -128
                }
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
            let text = (try? String(contentsOf: exitCodeURL, encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? "-1"
            return Int(text) ?? -1
        }.value

        stopFlag.value = true
        await tailTask.value

        let logContents = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""

        if exitCode == -128 {
            throw PrivilegedRunnerError.userCancelled
        }
        if exitCode != 0 {
            let detail = Self.buildDetailedErrorMessage(
                code: exitCode,
                appleScriptMessage: "",
                logContents: logContents
            )
            throw PrivilegedRunnerError.executionFailed(code: exitCode, message: detail)
        }

        // Automatically close only the Terminal window we opened once creation succeeds.
        if let windowID = launchedWindowID {
            Self.closeTerminalWindow(id: windowID)
        }

        return logContents
    }

    private static func closeTerminalWindow(id: Int) {
        let source = """
        try
            tell application "Terminal"
                set targetWin to first window whose id is \(id)
                close targetWin saving no
            end tell
        end try
        """
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.8) {
            var errorDict: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&errorDict)
        }
    }

    private static func buildDetailedErrorMessage(
        code: Int,
        appleScriptMessage: String,
        logContents: String
    ) -> String {
        var parts: [String] = []
        if !logContents.isEmpty {
            let tail = logContents
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .suffix(4)
                .joined(separator: " / ")
            if !tail.isEmpty {
                parts.append(tail)
            }
        } else if !appleScriptMessage.isEmpty {
            parts.append(appleScriptMessage)
        }

        let combined = logContents.lowercased() + " " + appleScriptMessage.lowercased()
        if combined.contains("operation not permitted")
            || combined.contains("errno 1")
            || combined.contains(".iaphysicalmedia")
            || combined.contains("code=513") {
            parts.append("해결 방법: [시스템 설정 → 개인정보 보호 및 보안 → 전체 디스크 접근 권한]에서 '터미널(Terminal)'을 켜고 다시 시도해 주세요.")
        } else if code == 250 || combined.contains("erase") || combined.contains("unmount") || combined.contains("busy") {
            parts.append("해결 방법: 디스크를 사용 중인 앱/Finder 창을 닫거나, 디스크 유틸리티에서 'Mac OS 확장(저널링) + GUID 파티션 맵'으로 먼저 포맷한 뒤 다시 시도해 보세요.")
        }
        return parts.isEmpty ? "알 수 없는 오류" : parts.joined(separator: "\n")
    }
}

private final class ManagedFlag: @unchecked Sendable {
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
