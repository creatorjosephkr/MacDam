import SwiftUI
import macUSBCore

struct DownloadSheetView: View {
    @Bindable var viewModel: AppViewModel
    @State private var accumulatedOffset: CGSize = .zero
    @State private var currentDrag: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture {
                    if !viewModel.isDownloading {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.showDownloadSheet = false
                        }
                    }
                }

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Apple 공식 macOS 설치 파일 다운로드")
                            .font(.system(size: 22, weight: .bold))
                        Text("softwareupdate 공식 카탈로그에서 전체 설치 파일을 내려받습니다.")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("닫기") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.showDownloadSheet = false
                        }
                    }
                    .controlSize(.large)
                    .font(.system(size: 15, weight: .semibold))
                    .disabled(viewModel.isDownloading)
                }

            // Save folder selector
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "folder.fill")
                        .foregroundStyle(.tint)
                        .font(.system(size: 24))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("저장 폴더")
                            .font(.system(size: 16, weight: .semibold))
                        Text("\(viewModel.downloadDirectory.path)  (여유 \(viewModel.downloadDirectoryFreeSpaceText))")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    Spacer()

                    if viewModel.isCustomDownloadDirectory {
                        Button("기본값") {
                            viewModel.resetDownloadDirectory()
                        }
                        .font(.system(size: 14, weight: .medium))
                        .disabled(viewModel.isDownloading)
                    }

                    Button("폴더 변경...") {
                        viewModel.chooseDownloadDirectory()
                    }
                    .controlSize(.large)
                    .font(.system(size: 14, weight: .semibold))
                    .disabled(viewModel.isDownloading)
                }

                if viewModel.isCustomDownloadDirectory {
                    Text("선택한 폴더에 Apple 공식 InstallAssistant.pkg 파일을 직접 다운로드합니다. (/Applications 용량을 사용하지 않습니다)")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
            )

            // Connected volumes capacity strip
            if !viewModel.mountedVolumes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("연결된 볼륨 (클릭하여 저장 위치 선택)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    let columnCount = min(max(viewModel.mountedVolumes.count, 1), 3)
                    let columns = Array(
                        repeating: GridItem(.flexible(minimum: 180), spacing: 10),
                        count: columnCount
                    )

                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(viewModel.mountedVolumes) { vol in
                            let isCurrent = viewModel.downloadDirectory.standardizedFileURL.path
                                .hasPrefix(vol.suggestedDownloadDirectory.standardizedFileURL.path)
                                && (vol.url.standardizedFileURL.path != "/" || !viewModel.isCustomDownloadDirectory)
                            VolumeCapacityCard(
                                volume: vol,
                                isSelected: isCurrent
                            ) {
                                viewModel.selectVolumeAsDownloadDirectory(vol)
                            }
                            .disabled(viewModel.isDownloading)
                        }
                    }
                }
            }

            if let pkgURL = viewModel.downloadedPackageURL {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("다운로드 완료: \(pkgURL.lastPathComponent)")
                            .font(.callout.weight(.semibold))
                        Text(pkgURL.path)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button("Finder에서 보기") {
                        viewModel.revealDownloadedPackage()
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            if let error = viewModel.downloadErrorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            if viewModel.isDownloading {
                VStack(alignment: .leading, spacing: 8) {
                    Text("macOS \(viewModel.downloadingVersion ?? "") 다운로드 중...")
                        .font(.headline)
                    HStack(spacing: 12) {
                        if let progress = viewModel.downloadProgress {
                            ProgressView(value: progress)
                        } else {
                            ProgressView()
                                .controlSize(.small)
                            Spacer()
                        }
                        Button("취소") {
                            viewModel.cancelDownload()
                        }
                        .tint(.red)
                    }
                    if let progress = viewModel.downloadProgress {
                        Text("\(Int(progress * 100))% — \(viewModel.downloadStatusText)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(viewModel.downloadStatusText)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            }

            if viewModel.isLoadingAvailable {
                Spacer()
                HStack {
                    Spacer()
                    ProgressView("목록 불러오는 중...")
                        .font(.body)
                    Spacer()
                }
                Spacer()
            } else if viewModel.availableInstallers.isEmpty {
                Spacer()
                Text("다운로드 가능한 설치 파일 목록이 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.availableInstallers) { item in
                            HStack(spacing: 14) {
                                OSWallpaperCircleIcon(
                                    title: item.title,
                                    version: item.version,
                                    size: 40,
                                    showShadow: false
                                )

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text("\(item.title) \(item.version)")
                                            .font(.system(size: 18, weight: .semibold))
                                        if item.isAppleSiliconOnly {
                                            Text("Apple Silicon 전용 · Intel Mac 미지원")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(.red)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 2)
                                                .background(Color.red.opacity(0.12), in: Capsule())
                                        }
                                    }
                                    Text("빌드 \(item.build) · 크기 \(item.formattedSize)")
                                        .font(.system(size: 14))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("다운로드") {
                                    viewModel.downloadInstaller(item)
                                }
                                .controlSize(.large)
                                .font(.system(size: 15, weight: .semibold))
                                .disabled(viewModel.isDownloading)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.secondary.opacity(0.16), lineWidth: 1)
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(24)
        .frame(width: 820, height: 640)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(nsColor: .textBackgroundColor))
                .shadow(color: Color.black.opacity(0.18), radius: 22, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.secondary.opacity(0.22), lineWidth: 1)
        )
        .offset(
            x: accumulatedOffset.width + currentDrag.width,
            y: accumulatedOffset.height + currentDrag.height
        )
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    currentDrag = value.translation
                }
                .onEnded { value in
                    accumulatedOffset = CGSize(
                        width: accumulatedOffset.width + value.translation.width,
                        height: accumulatedOffset.height + value.translation.height
                    )
                    currentDrag = .zero
                }
        )
        }
    }
}

private struct VolumeCapacityCard: View {
    let volume: ConnectedVolume
    let isSelected: Bool
    let onTap: () -> Void

    private var isLowSpace: Bool {
        volume.availableBytes < 20_000_000_000
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: volume.iconName)
                        .font(.system(size: 18))
                        .foregroundStyle(isSelected ? Color.accentColor : (isLowSpace ? Color.orange : Color.secondary))
                    Text(volume.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                ProgressView(value: volume.usedRatio)
                    .tint(isLowSpace ? .orange : .accentColor)

                HStack {
                    Text("\(volume.formattedAvailable) 남음")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isLowSpace ? Color.orange : Color.primary)
                    Spacer()
                    Text("전체 \(volume.formattedTotal)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? Color.accentColor.opacity(0.09) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.22), lineWidth: isSelected ? 1.8 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
