import SwiftUI
import macUSBCore

struct InstallerStepView: View {
    @Bindable var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("macOS 설치 파일 선택")
                    .font(.system(size: 24, weight: .bold))

                Spacer()

                Button {
                    viewModel.showDownloadSheet = true
                    Task { await viewModel.loadAvailableInstallers() }
                } label: {
                    HStack(spacing: 8) {
                        DownloadCloudVectorIcon()
                            .frame(width: 22, height: 22)
                        Text("공식 설치 파일 다운로드")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                }
                .controlSize(.large)

                Button {
                    viewModel.addInstallerManually()
                } label: {
                    HStack(spacing: 8) {
                        FolderAppVectorIcon()
                            .frame(width: 22, height: 22)
                        Text("앱 파일 직접 선택")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                }
                .controlSize(.large)

                Button {
                    Task { await viewModel.refreshInstallers() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 22, height: 22)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 5)
                }
                .controlSize(.large)
                .help("설치 앱 다시 스캔")
                .disabled(viewModel.isScanningInstallers)
            }

            if let error = viewModel.installerErrorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.orange)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            if viewModel.isScanningInstallers {
                Spacer()
                HStack {
                    Spacer()
                    ProgressView("설치 파일 스캔 중...")
                    Spacer()
                }
                Spacer()
            } else if viewModel.installers.isEmpty {
                emptyState
            } else {
                let readyApps = viewModel.installers.filter { $0.isReadyForUSB }
                let pendingPackages = viewModel.installers.filter { !$0.isReadyForUSB }

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        if !readyApps.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeaderBadge(
                                    title: "USB 제작용 설치 앱 (.app)",
                                    subtitle: nil
                                )
                                ForEach(readyApps) { app in
                                    InstallerRowView(
                                        app: app,
                                        isSelected: viewModel.selectedInstaller?.id == app.id,
                                        isPackageAlreadyInstalled: false,
                                        onSelect: { viewModel.selectedInstaller = app },
                                        onOpenPackage: { viewModel.openInstallerPackage(app) },
                                        onReveal: { viewModel.revealInstallerInFinder(app) },
                                        onDelete: { viewModel.installerPendingDelete = app }
                                    )
                                }
                            }
                        }

                        if !pendingPackages.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeaderBadge(
                                    title: "다운로드한 설치 패키지 (.pkg)",
                                    subtitle: nil
                                )
                                packageGuideBanner
                                ForEach(pendingPackages) { app in
                                    let alreadyInstalled = readyApps.contains { ready in
                                        if let pkgBuild = app.build, !pkgBuild.isEmpty,
                                           let appBuild = ready.build, !appBuild.isEmpty,
                                           pkgBuild == appBuild {
                                            return true
                                        }
                                        if app.version != "패키지", ready.version == app.version {
                                            return true
                                        }
                                        return false
                                    }
                                    InstallerRowView(
                                        app: app,
                                        isSelected: viewModel.selectedInstaller?.id == app.id,
                                        isPackageAlreadyInstalled: alreadyInstalled,
                                        onSelect: { viewModel.selectedInstaller = app },
                                        onOpenPackage: { viewModel.openInstallerPackage(app) },
                                        onReveal: { viewModel.revealInstallerInFinder(app) },
                                        onDelete: { viewModel.installerPendingDelete = app }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .alert(
            "설치 파일 삭제",
            isPresented: Binding(
                get: { viewModel.installerPendingDelete != nil },
                set: { if !$0 { viewModel.installerPendingDelete = nil } }
            ),
            presenting: viewModel.installerPendingDelete
        ) { app in
            Button("휴지통으로 이동", role: .destructive) {
                viewModel.deleteInstaller(app)
            }
            Button("취소", role: .cancel) {
                viewModel.installerPendingDelete = nil
            }
        } message: { app in
            Text("'\(app.displayName)'(\(app.formattedSize)) 파일을 휴지통으로 이동할까요?")
        }
        .sheet(item: $viewModel.insufficientSpaceInfo) { info in
            InsufficientSpaceSheetView(
                info: info,
                onContinueAnyway: {
                    let pkgURL = info.packageURL
                    viewModel.insufficientSpaceInfo = nil
                    NSWorkspace.shared.open(pkgURL)
                },
                onClose: {
                    viewModel.insufficientSpaceInfo = nil
                }
            )
        }
    }

    private var packageGuideBanner: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(.orange)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 6) {
                Text("설치 패키지(.pkg) 안내 — USB 제작 전 먼저 앱을 설치하세요")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.primary)
                Text("① 오른쪽의 [설치 실행] 버튼으로 macOS 설치 앱(Install macOS *.app)을 먼저 설치합니다.\n② 설치가 완료되면 상단 새로고침(↻)을 누른 뒤, 새로 생긴 설치 앱(.app)을 선택해 USB 설치 디스크를 만듭니다.")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.orange.opacity(0.45), lineWidth: 1.5)
        )
    }

    private var emptyState: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "macwindow.badge.plus")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("설치된 macOS 설치 앱을 찾지 못했습니다")
                .font(.system(size: 24, weight: .bold))
            Text("Apple 공식 서버에서 설치 파일을 다운로드하거나\n직접 보유한 'Install macOS *.app' 파일을 선택하세요.")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 24) {
                BigActionButton(
                    title: "공식 설치 파일 다운로드",
                    subtitle: "Apple 서버에서 최신 버전 내려받기",
                    isPrimary: true
                ) {
                    DownloadCloudVectorIcon()
                        .frame(width: 48, height: 48)
                } action: {
                    viewModel.showDownloadSheet = true
                    Task { await viewModel.loadAvailableInstallers() }
                }

                BigActionButton(
                    title: "앱 파일 직접 선택",
                    subtitle: "보유 중인 Install macOS *.app 열기",
                    isPrimary: false
                ) {
                    FolderAppVectorIcon()
                        .frame(width: 48, height: 48)
                } action: {
                    viewModel.addInstallerManually()
                }
            }
            .padding(.top, 8)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

private struct BigActionButton<Icon: View>: View {
    let title: String
    let subtitle: String
    let isPrimary: Bool
    @ViewBuilder let icon: () -> Icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 14) {
                icon()
                    .foregroundStyle(isPrimary ? .white : .accentColor)

                Text(title)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(isPrimary ? .white : .primary)

                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(isPrimary ? Color.white.opacity(0.9) : Color.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
            .frame(width: 320, height: 186)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isPrimary ? Color.accentColor : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isPrimary ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: 1.5)
            )
            .shadow(color: Color.black.opacity(isPrimary ? 0.14 : 0.06), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
    }
}

/// Crisp vector cloud-download icon (SVG Path equivalent).
private struct DownloadCloudVectorIcon: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let strokeWidth = max(1.8, w * 0.075)

            ZStack {
                // Cloud outline
                Path { p in
                    p.move(to: CGPoint(x: w * 0.28, y: h * 0.68))
                    p.addLine(to: CGPoint(x: w * 0.22, y: h * 0.68))
                    p.addCurve(
                        to: CGPoint(x: w * 0.25, y: h * 0.34),
                        control1: CGPoint(x: w * 0.06, y: h * 0.68),
                        control2: CGPoint(x: w * 0.05, y: h * 0.36)
                    )
                    p.addCurve(
                        to: CGPoint(x: w * 0.72, y: h * 0.28),
                        control1: CGPoint(x: w * 0.30, y: h * 0.10),
                        control2: CGPoint(x: w * 0.68, y: h * 0.08)
                    )
                    p.addCurve(
                        to: CGPoint(x: w * 0.78, y: h * 0.68),
                        control1: CGPoint(x: w * 0.94, y: h * 0.30),
                        control2: CGPoint(x: w * 0.96, y: h * 0.68)
                    )
                    p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.68))
                }
                .stroke(style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))

                // Down arrow
                Path { p in
                    p.move(to: CGPoint(x: w * 0.50, y: h * 0.42))
                    p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.88))
                    p.move(to: CGPoint(x: w * 0.33, y: h * 0.72))
                    p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.89))
                    p.addLine(to: CGPoint(x: w * 0.67, y: h * 0.72))
                }
                .stroke(style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Crisp vector folder-with-app icon (SVG Path equivalent).
private struct FolderAppVectorIcon: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let strokeWidth = max(1.8, w * 0.075)

            ZStack {
                // Folder outline
                Path { p in
                    p.move(to: CGPoint(x: w * 0.12, y: h * 0.24))
                    p.addLine(to: CGPoint(x: w * 0.38, y: h * 0.24))
                    p.addLine(to: CGPoint(x: w * 0.47, y: h * 0.34))
                    p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.34))
                    p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.82))
                    p.addLine(to: CGPoint(x: w * 0.12, y: h * 0.82))
                    p.closeSubpath()
                }
                .stroke(style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))

                // Plus / select app glyph inside folder
                Path { p in
                    p.move(to: CGPoint(x: w * 0.50, y: h * 0.47))
                    p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.71))
                    p.move(to: CGPoint(x: w * 0.38, y: h * 0.59))
                    p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.59))
                }
                .stroke(style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct SectionHeaderBadge: View {
    let title: String
    let subtitle: String?

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.primary)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.top, 4)
    }
}

private struct OSCircleIcon: View {
    let isReadyForUSB: Bool
    let isSelected: Bool
    let isPackageAlreadyInstalled: Bool

    private var gradientColors: [Color] {
        if isReadyForUSB {
            return isSelected
                ? [Color.accentColor, Color.cyan]
                : [Color.blue, Color.indigo]
        } else if isPackageAlreadyInstalled {
            return [Color.green, Color.mint]
        } else {
            return [Color.orange, Color.yellow]
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 46, height: 46)
                .shadow(color: (gradientColors.first ?? .accentColor).opacity(0.25), radius: 4, y: 2)

            Image(systemName: "apple.logo")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}

private struct InstallerRowView: View {
    let app: InstallerApp
    let isSelected: Bool
    let isPackageAlreadyInstalled: Bool
    let onSelect: () -> Void
    let onOpenPackage: () -> Void
    let onReveal: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                // Top row: OS icon + title + all status badges on one single line
                HStack(spacing: 14) {
                    OSWallpaperCircleIcon(
                        title: app.displayName,
                        version: app.version,
                        size: 46
                    )

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Text(app.displayName)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            if app.isAppleSiliconOnly {
                                Text("Apple Silicon 전용 · Intel Mac 미지원")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.red)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.red.opacity(0.12), in: Capsule())
                            }

                            if app.kind == .package {
                                if isPackageAlreadyInstalled {
                                    Label("설치 됨", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.green)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.green.opacity(0.15), in: Capsule())
                                } else {
                                    Text("앱 설치 필요")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.orange)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.orange.opacity(0.15), in: Capsule())
                                }

                                Text("설치 패키지 (.pkg)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.orange)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.orange.opacity(0.15), in: Capsule())
                            }
                        }

                        HStack(spacing: 14) {
                            Text("버전 \(app.version)")
                            if let build = app.build {
                                Text("빌드 \(build)")
                            }
                            Text("크기 \(app.formattedSize)")
                            if app.isReadyForUSB {
                                Text("권장 \(app.formattedRequiredDisk)+")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }

                // Bottom row: file path on left, action buttons & checkmark on right
                HStack(spacing: 12) {
                    Text(app.url.path)
                        .font(.system(size: 13))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.leading, 60)

                    Spacer(minLength: 12)

                    if app.kind == .package {
                        Button {
                            onOpenPackage()
                        } label: {
                            Text(isPackageAlreadyInstalled ? "다시 설치" : "설치 실행")
                                .font(.system(size: 14, weight: .semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                        }
                        .controlSize(.large)
                    }

                    Button {
                        onReveal()
                    } label: {
                        Image(systemName: app.kind == .package ? "folder" : "magnifyingglass")
                            .font(.system(size: 15))
                    }
                    .buttonStyle(.borderless)
                    .help(app.kind == .package ? "폴더에서 보기" : "Finder에서 보기")

                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 15))
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.borderless)
                    .help("휴지통으로 이동")

                    Group {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(.tint)
                        } else {
                            Circle()
                                .stroke(Color.secondary.opacity(0.4), lineWidth: 1.5)
                                .frame(width: 24, height: 24)
                        }
                    }
                    .frame(width: 28, alignment: .center)
                }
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
        .buttonStyle(.plain)
    }
}
