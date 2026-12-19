import SwiftUI
import AppKit
import macUSBCore

struct ContentView: View {
    @Bindable var viewModel: AppViewModel

    var body: some View {
        ZStack {
            Group {
                if viewModel.showWelcome {
                    WelcomeView {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            viewModel.showWelcome = false
                        }
                    }
                    .transition(.opacity)
                } else {
                    VStack(spacing: 0) {
                        HeaderStepperView(
                            currentStep: viewModel.currentStep,
                            isRunning: viewModel.creationPhase.isRunning,
                            canSelectStep: { step in
                                switch step {
                                case .selectInstaller:
                                    return true
                                case .selectDisk:
                                    return viewModel.selectedInstaller?.isReadyForUSB == true
                                case .confirmAndCreate:
                                    return viewModel.selectedInstaller?.isReadyForUSB == true
                                        && viewModel.selectedDisk?.eligibility(for: viewModel.selectedInstaller).isSelectable == true
                                }
                            },
                            onSelectStep: { step in
                                if step != .confirmAndCreate {
                                    viewModel.eraseConfirmed = false
                                }
                                if step == .confirmAndCreate && !viewModel.creationPhase.isRunning {
                                    viewModel.creationPhase = .idle
                                }
                                viewModel.currentStep = step
                            },
                            onShowGuide: {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    viewModel.showWelcome = true
                                }
                            }
                        )
                        .padding(.horizontal, 24)
                        .padding(.vertical, 16)

                        Divider()

                        Group {
                            switch viewModel.currentStep {
                            case .selectInstaller:
                                InstallerStepView(viewModel: viewModel)
                            case .selectDisk:
                                DiskStepView(viewModel: viewModel)
                            case .confirmAndCreate:
                                CreateStepView(viewModel: viewModel)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(24)

                        Divider()

                        footerBar
                            .padding(.horizontal, 24)
                            .padding(.vertical, 14)
                    }
                    .transition(.opacity)
                }
            }
            .blur(radius: (viewModel.showDownloadSheet || viewModel.showTerminalConfirmSheet) ? 6 : 0)
            .animation(.easeInOut(duration: 0.18), value: viewModel.showDownloadSheet || viewModel.showTerminalConfirmSheet)

            if viewModel.showDownloadSheet {
                DownloadSheetView(viewModel: viewModel)
                    .transition(.opacity)
            }

            if viewModel.showTerminalConfirmSheet {
                TerminalLaunchSheetView(
                    installerName: viewModel.selectedInstaller?.displayName ?? "macOS 설치 앱",
                    diskName: viewModel.selectedDisk?.mediaName ?? "대상 디스크",
                    onCancel: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.showTerminalConfirmSheet = false
                        }
                    },
                    onOpenTerminal: {
                        Task { await viewModel.startCreation() }
                    }
                )
                .transition(.opacity)
            }

            if viewModel.showSponsorModal {
                SponsorModalView {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewModel.showSponsorModal = false
                    }
                }
                .transition(.opacity)
            }

            if viewModel.showPrivacyModal {
                PrivacyPolicyModalView {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewModel.showPrivacyModal = false
                    }
                }
                .transition(.opacity)
            }

            if let update = viewModel.availableUpdate {
                UpdateModalView(
                    release: update,
                    currentVersion: UpdateChecker.currentAppVersion,
                    onLater: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.availableUpdate = nil
                        }
                    },
                    onDownloadAndQuit: {
                        viewModel.openUpdateAndQuit(update)
                    }
                )
                .transition(.opacity)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                HStack(spacing: 10) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.showPrivacyModal = true
                        }
                    } label: {
                        Text("개인정보처리방침")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.primary.opacity(0.85))
                    }
                    .buttonStyle(.borderless)
                    .help("개인정보처리방침 보기")

                    Rectangle()
                        .fill(Color.secondary.opacity(0.45))
                        .frame(width: 1, height: 14)

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.showSponsorModal = true
                        }
                    } label: {
                        SponsorToolbarIcon()
                    }
                    .buttonStyle(.borderless)
                    .help("후원하기")

                    Rectangle()
                        .fill(Color.secondary.opacity(0.45))
                        .frame(width: 1, height: 14)

                    Button {
                        NSApplication.shared.terminate(nil)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "power")
                                .font(.system(size: 13, weight: .bold))
                            Text("종료")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(Color.primary.opacity(0.85))
                    }
                    .buttonStyle(.borderless)
                    .help("MacDAM 종료")
                }
                .padding(.trailing, 4)
            }
        }
        .task {
            await viewModel.refreshAll()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if !viewModel.showWelcome && viewModel.currentStep == .selectInstaller && !viewModel.isScanningInstallers {
                Task { await viewModel.refreshInstallers() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            viewModel.cleanupActiveDownloadOnTermination()
        }
    }

    private var footerBar: some View {
        HStack {
            if !viewModel.creationPhase.isRunning {
                Button {
                    if viewModel.currentStep == .selectInstaller {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            viewModel.showWelcome = true
                        }
                    } else if let prev = WizardStep(rawValue: viewModel.currentStep.rawValue - 1) {
                        viewModel.currentStep = prev
                        if prev != .confirmAndCreate {
                            viewModel.eraseConfirmed = false
                        }
                    }
                } label: {
                    Text("이전")
                        .font(.system(size: 18, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                }
                .controlSize(.large)
                .keyboardShortcut(.leftArrow, modifiers: [.command])
            }

            Spacer()

            switch viewModel.currentStep {
            case .selectInstaller:
                if viewModel.installers.contains(where: { $0.isReadyForUSB }) {
                    Text("바로 USB 부팅 디스크를 만들 수 있습니다.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 10)
                }

                Button {
                    viewModel.currentStep = .selectDisk
                } label: {
                    Text("다음: 디스크 선택")
                        .font(.system(size: 18, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!viewModel.canGoNext)
                .keyboardShortcut(.defaultAction)

            case .selectDisk:
                Button {
                    viewModel.eraseConfirmed = false
                    viewModel.creationPhase = .idle
                    viewModel.currentStep = .confirmAndCreate
                } label: {
                    Text("다음: 최종 확인")
                        .font(.system(size: 18, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!viewModel.canGoNext)
                .keyboardShortcut(.defaultAction)

            case .confirmAndCreate:
                if case .completed = viewModel.creationPhase {
                    Button {
                        viewModel.resetToStart()
                    } label: {
                        Text("새 설치 디스크 만들기")
                            .font(.system(size: 18, weight: .bold))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                } else {
                    Button {
                        viewModel.requestStartCreation()
                    } label: {
                        Text(viewModel.creationPhase.isRunning ? "생성 중..." : "부팅 디스크 만들기")
                            .font(.system(size: 18, weight: .bold))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(.red)
                    .disabled(!viewModel.canStartCreation)
                }
            }
        }
    }
}

private struct HeaderStepperView: View {
    let currentStep: WizardStep
    let isRunning: Bool
    let canSelectStep: (WizardStep) -> Bool
    let onSelectStep: (WizardStep) -> Void
    let onShowGuide: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "externaldrive.badge.checkmark")
                    .font(.system(size: 28))
                    .foregroundStyle(.tint)

                VStack(alignment: .leading, spacing: 2) {
                    Text("맥담(MacDam)")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("Mac OS USB 부팅 디스크 제작")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 16)

            HStack(spacing: 10) {
                Button(action: onShowGuide) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(Color.secondary.opacity(0.65))
                }
                .buttonStyle(.plain)
                .disabled(isRunning)
                .help("처음 안내 화면으로 이동")

                Rectangle()
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 14, height: 1)

                ForEach(WizardStep.allCases) { step in
                    let isActive = step == currentStep
                    let isDone = step.rawValue < currentStep.rawValue
                    let isEnabled = !isRunning && canSelectStep(step)

                    Button {
                        onSelectStep(step)
                    } label: {
                        HStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(isActive ? Color.accentColor : (isDone ? Color.green : Color.secondary.opacity(0.35)))
                                    .frame(width: 30, height: 30)
                                if isDone {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(.white)
                                } else {
                                    Text("\(step.rawValue + 1)")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(isActive ? .white : .primary)
                                }
                            }
                            Text(step.title)
                                .font(.system(size: 17, weight: isActive ? .bold : .semibold))
                                .foregroundStyle(isActive ? Color.primary : Color.primary.opacity(0.85))
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .contentShape(Rectangle())
                        .opacity(isEnabled || isActive ? 1.0 : 0.78)
                    }
                    .buttonStyle(.plain)
                    .disabled(!isEnabled || isActive)

                    if step != WizardStep.allCases.last {
                        Rectangle()
                            .fill(Color.secondary.opacity(0.3))
                            .frame(width: 14, height: 1)
                    }
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}
