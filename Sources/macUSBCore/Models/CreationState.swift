import Foundation

public enum WizardStep: Int, CaseIterable, Identifiable, Sendable {
    case selectInstaller = 0
    case selectDisk = 1
    case confirmAndCreate = 2

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .selectInstaller: return "설치 파일 선택"
        case .selectDisk: return "디스크 선택"
        case .confirmAndCreate: return "확인 및 생성"
        }
    }

    public var iconName: String {
        switch self {
        case .selectInstaller: return "macwindow.badge.plus"
        case .selectDisk: return "externaldrive.fill"
        case .confirmAndCreate: return "bolt.shield.fill"
        }
    }
}

public enum CreationPhase: Equatable, Sendable {
    case idle
    case authenticating
    case erasing(progress: Double)
    case copyingEssentialFiles
    case makingBootable
    case copyingInstaller(progress: Double)
    case finishing
    case completed(volumeURL: URL?)
    case failed(message: String)
    case cancelled

    public var title: String {
        switch self {
        case .idle: return "준비됨"
        case .authenticating: return "관리자 권한 인증 대기 중..."
        case .erasing: return "디스크 초기화 중..."
        case .copyingEssentialFiles: return "필수 부팅 파일 복사 중..."
        case .makingBootable: return "부팅 가능 디스크 설정 중..."
        case .copyingInstaller: return "macOS 설치 파일 복사 중..."
        case .finishing: return "마무리 중..."
        case .completed: return "부팅 설치 디스크 생성 완료!"
        case .failed: return "생성 실패"
        case .cancelled: return "작업 취소됨"
        }
    }

    public var overallProgress: Double {
        switch self {
        case .idle: return 0
        case .authenticating: return 0.02
        case .erasing(let p): return 0.05 + 0.10 * min(max(p, 0), 1)
        case .copyingEssentialFiles: return 0.20
        case .makingBootable: return 0.30
        case .copyingInstaller(let p): return 0.35 + 0.60 * min(max(p, 0), 1)
        case .finishing: return 0.97
        case .completed: return 1.0
        case .failed, .cancelled: return 0
        }
    }

    /// Raw percentage reported by `createinstallmedia` for the active stage (1:1 with Terminal).
    public var stageProgress: Double? {
        switch self {
        case .erasing(let p), .copyingInstaller(let p):
            return min(max(p, 0), 1)
        default:
            return nil
        }
    }

    /// 0: 초기화, 1: 필수 파일, 2: 부팅 설정, 3: 설치 파일 복사, 4: 완료
    public var stageIndex: Int {
        switch self {
        case .idle, .authenticating, .erasing: return 0
        case .copyingEssentialFiles: return 1
        case .makingBootable: return 2
        case .copyingInstaller: return 3
        case .finishing, .completed: return 4
        case .failed, .cancelled: return -1
        }
    }

    public var isRunning: Bool {
        switch self {
        case .authenticating, .erasing, .copyingEssentialFiles, .makingBootable, .copyingInstaller, .finishing:
            return true
        case .idle, .completed, .failed, .cancelled:
            return false
        }
    }
}
