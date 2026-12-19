import SwiftUI
import macUSBCore

struct DiskStepView: View {
    @Bindable var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("대상 외장 디스크 선택")
                        .font(.system(size: 24, weight: .bold))
                    Text("안전을 위해 내장/시스템 디스크와 64GB 이상 디스크는 목록에서 제외됩니다.")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    Task { await viewModel.refreshDisks() }
                } label: {
                    Label("새로고침", systemImage: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                }
                .controlSize(.large)
                .disabled(viewModel.isScanningDisks)
            }

            if let installer = viewModel.selectedInstaller {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.tint)
                    Text("선택한 설치 파일: **\(installer.displayName) \(installer.version)** (권장 디스크 용량: \(installer.formattedRequiredDisk) 이상)")
                        .font(.system(size: 15))
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            if let status = viewModel.diskStepStatusMessage {
                HStack(spacing: 8) {
                    Image(systemName: viewModel.diskStepStatusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(viewModel.diskStepStatusIsError ? .red : .green)
                    Text(status)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(viewModel.diskStepStatusIsError ? Color.red : Color.green)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    (viewModel.diskStepStatusIsError ? Color.red : Color.green).opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 8)
                )
            }

            if viewModel.isScanningDisks {
                Spacer()
                HStack {
                    Spacer()
                    ProgressView("외장 디스크 탐색 중...")
                    Spacer()
                }
                Spacer()
            } else if viewModel.disks.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "externaldrive.badge.questionmark")
                        .font(.system(size: 42))
                        .foregroundStyle(.secondary)
                    Text("연결된 외장 USB/디스크가 없습니다")
                        .font(.headline)
                    Text("USB 플래시 드라이브나 외장 SSD를 연결한 뒤 [새로고침]을 눌러주세요.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("디스크 다시 확인") {
                        Task { await viewModel.refreshDisks() }
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(viewModel.disks) { disk in
                            DiskRowView(
                                disk: disk,
                                eligibility: disk.eligibility(for: viewModel.selectedInstaller),
                                isSelected: viewModel.selectedDisk?.id == disk.id,
                                isEjecting: viewModel.ejectingDiskID == disk.id,
                                onSelect: {
                                    if disk.eligibility(for: viewModel.selectedInstaller).isSelectable {
                                        viewModel.selectedDisk = disk
                                    }
                                },
                                onEject: {
                                    Task { await viewModel.ejectDiskFromList(disk) }
                                }
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

private struct DiskRowView: View {
    let disk: TargetDisk
    let eligibility: DiskEligibility
    let isSelected: Bool
    let isEjecting: Bool
    let onSelect: () -> Void
    let onEject: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onSelect) {
                HStack(spacing: 14) {
                    Image(systemName: disk.isRemovable ? "sdcard.fill" : "externaldrive.fill")
                        .font(.title2)
                        .foregroundStyle(iconColor)
                        .frame(width: 42, height: 42)
                        .background(RoundedRectangle(cornerRadius: 10).fill(iconColor.opacity(0.12)))

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Text(disk.mediaName)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(eligibility.isSelectable ? .primary : .secondary)
                            Text(disk.deviceIdentifier)
                                .font(.system(size: 14, design: .monospaced))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.15), in: Capsule())
                            if let proto = disk.busProtocol {
                                Text(proto)
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text("용량 \(disk.formattedSize) · 볼륨: \(disk.volumeSummary)")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)

                        switch eligibility {
                        case .eligible:
                            EmptyView()
                        case .warning(let reason):
                            Label(reason, systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.orange)
                        case .ineligible(let reason):
                            Label(reason, systemImage: "xmark.octagon.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.red)
                        }
                    }

                    Spacer()

                    if isSelected && eligibility.isSelectable {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.tint)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!eligibility.isSelectable)
            .opacity(eligibility.isSelectable ? 1.0 : 0.65)

            Button(action: onEject) {
                HStack(spacing: 6) {
                    Image(systemName: "eject.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text(isEjecting ? "추출 중..." : "안전하게 추출")
                        .font(.system(size: 14, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .controlSize(.large)
            .disabled(isEjecting)
            .help("이 디스크를 안전하게 추출합니다")
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? Color.accentColor.opacity(0.08) : Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.2), lineWidth: isSelected ? 1.8 : 1)
        )
    }

    private var iconColor: Color {
        switch eligibility {
        case .eligible: return .accentColor
        case .warning: return .orange
        case .ineligible: return .secondary
        }
    }
}
