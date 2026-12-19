import Foundation
import IOKit.pwr_mgt

/// Prevents macOS idle sleep while a long-running disk creation job is active.
public final class SleepPreventer: @unchecked Sendable {
    private var assertionID: IOPMAssertionID = 0
    private var isActive = false
    private let lock = NSLock()

    public init() {}

    public func begin(reason: String = "MacDAM 부팅 설치 디스크 생성 중") {
        lock.lock()
        defer { lock.unlock() }
        guard !isActive else { return }

        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID
        )
        if result == kIOReturnSuccess {
            isActive = true
        }
    }

    public func end() {
        lock.lock()
        defer { lock.unlock() }
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        isActive = false
    }

    deinit {
        end()
    }
}
