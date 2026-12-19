import SwiftUI
import AppKit
import macUSBCore

struct InsufficientSpaceInfo: Identifiable {
    let id = UUID()
    let packageURL: URL
    let volume: ConnectedVolume?
    let targetPath: String
    let availableBytes: Int64
    let requiredBytes: Int64

    var shortageBytes: Int64 {
        max(0, requiredBytes - availableBytes)
    }

    var formattedAvailable: String {
        ByteCountFormatter.string(fromByteCount: availableBytes, countStyle: .file)
    }

    var formattedRequired: String {
        ByteCountFormatter.string(fromByteCount: requiredBytes, countStyle: .file)
    }

    var formattedShortage: String {
        ByteCountFormatter.string(fromByteCount: shortageBytes, countStyle: .file)
    }
}

struct InsufficientSpaceSheetView: View {
    let info: InsufficientSpaceInfo
    let onContinueAnyway: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            // Header
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.16))
                        .frame(width: 68, height: 68)
                    Image(systemName: "externaldrive.badge.exclamationmark")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(.orange)
                }

                Text("설치 대상 디스크 용량 부족")
                    .font(.system(size: 22, weight: .bold))

                Text("여유 공간이 부족하여 macOS 설치 앱 설치를 진행할 수 없습니다.")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Reused DownloadSheet-style volume capacity card
            if let vol = info.volume {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: vol.iconName)
                            .font(.system(size: 20))
                            .foregroundStyle(.orange)
                        Text(vol.name)
                            .font(.system(size: 16, weight: .semibold))
                        Text("(\(info.targetPath))")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }

                    ProgressView(value: vol.usedRatio)
                        .tint(.orange)

                    HStack {
                        Text("\(vol.formattedAvailable) 남음")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.orange)
                        Spacer()
                        Text("전체 \(vol.formattedTotal)")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.orange.opacity(0.45), lineWidth: 1.5)
                )
            }

            // 3 Metric boxes
            HStack(spacing: 12) {
                MetricBox(title: "현재 남은 용량", value: info.formattedAvailable, color: .orange)
                MetricBox(title: "필요한 권장 용량", value: "약 \(info.formattedRequired)", color: .primary)
                MetricBox(title: "부족한 용량", value: info.formattedShortage, color: .red)
            }

            // Guidance box
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.orange)
                    .padding(.top, 2)
                Text("공간을 확보하거나, 설치 프로그램에서 '설치 위치 변경...'을 눌러 여유 있는 다른 볼륨에 설치할 수 있습니다. (설치된 앱은 자동 인식됩니다)")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(12)
            .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

            // Actions
            HStack(spacing: 12) {
                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.settings.Storage") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label("저장 공간 설정 열기", systemImage: "gearshape")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                }
                .controlSize(.large)

                Button {
                    onContinueAnyway()
                } label: {
                    Text("다른 위치에 설치...")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                }
                .controlSize(.large)

                Spacer()

                Button {
                    onClose()
                } label: {
                    Text("확인")
                        .font(.system(size: 16, weight: .bold))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(26)
        .frame(width: 600)
    }
}

private struct MetricBox: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
        )
    }
}
