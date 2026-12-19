import SwiftUI

struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 10)

            // Hero illustration
            HeroJourneyIllustration()
                .frame(height: 180)

            // Headline
            VStack(spacing: 10) {
                Text("macOS 부팅 USB, 쉽고 안전하게")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.primary)

                Text("공식 설치 파일 다운로드부터 설치, 부팅 가능한 USB 디스크 제작까지\n아래 순서대로 따라 하면 누구나 간편하게 완성할 수 있습니다.")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            // Visual 4-step illustrated workflow
            HStack(alignment: .top, spacing: 10) {
                WorkflowStageGraphic(
                    stepNumber: 1,
                    icon: "icloud.and.arrow.down.fill",
                    gradientColors: [Color.blue, Color.cyan],
                    title: "설치 파일 다운로드",
                    description: "Apple 공식 서버에서\n설치 패키지(.pkg) 받기"
                )

                FlowConnectorArrow()

                WorkflowStageGraphic(
                    stepNumber: 2,
                    icon: "shippingbox.and.arrow.backward.fill",
                    gradientColors: [Color.orange, Color.yellow],
                    title: "설치 앱 설치",
                    description: "패키지를 실행해\nmacOS 설치 앱(.app) 생성"
                )

                FlowConnectorArrow()

                WorkflowStageGraphic(
                    stepNumber: 3,
                    icon: "externaldrive.fill.badge.plus",
                    gradientColors: [Color.purple, Color.indigo],
                    title: "USB 디스크 선택",
                    description: "외장 USB/SSD 연결\n(내장 디스크 자동 보호)"
                )

                FlowConnectorArrow()

                WorkflowStageGraphic(
                    stepNumber: 4,
                    icon: "checkmark.seal.fill",
                    gradientColors: [Color.green, Color.mint],
                    title: "부팅 USB 완성",
                    description: "자동 복사 및 완료 후\n안전하게 꺼내기"
                )
            }
            .padding(.horizontal, 12)

            // Trust / Safety pills (no heavy boxes)
            HStack(spacing: 16) {
                FeaturePill(icon: "apple.logo", text: "Apple 공식 도구만 사용")
                FeaturePill(icon: "shield.lefthalf.filled", text: "내장 디스크 포맷 원천 차단")
                FeaturePill(icon: "speedometer", text: "실시간 진행률·속도 표시")
            }

            // Primary CTA
            Button {
                onStart()
            } label: {
                HStack(spacing: 10) {
                    Text("시작하기")
                        .font(.system(size: 20, weight: .bold))
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 22))
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)

            Spacer(minLength: 10)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Custom layered vector hero graphic showing Cloud -> App -> Bootable USB Drive.
private struct HeroJourneyIllustration: View {
    @State private var float = false

    var body: some View {
        ZStack {
            // Soft ambient glow
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [Color.accentColor.opacity(0.22), Color.clear],
                        center: .center,
                        startRadius: 20,
                        endRadius: 220
                    )
                )
                .frame(width: 480, height: 150)

            HStack(spacing: 34) {
                // Cloud / Download icon bubble
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(LinearGradient(colors: [.blue.opacity(0.9), .cyan.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 92, height: 92)
                        .shadow(color: .blue.opacity(0.32), radius: 14, y: 8)
                    Image(systemName: "arrow.down.app.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(.white)
                }
                .offset(y: float ? -5 : 4)

                // Connecting chevrons
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right").opacity(0.35)
                    Image(systemName: "chevron.right").opacity(0.65)
                    Image(systemName: "chevron.right").opacity(1.0)
                }
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.accentColor)

                // Center macOS Installer App icon
                ZStack {
                    RoundedRectangle(cornerRadius: 30)
                        .fill(LinearGradient(colors: [Color(red: 0.16, green: 0.18, blue: 0.25), Color(red: 0.28, green: 0.32, blue: 0.44)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 120, height: 120)
                        .shadow(color: .black.opacity(0.26), radius: 18, y: 10)
                    Image(systemName: "apple.logo")
                        .font(.system(size: 54))
                        .foregroundStyle(
                            LinearGradient(colors: [.white, .white.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                        )
                    // Small verified badge
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.white, .green)
                        .offset(x: 42, y: 42)
                        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                }
                .offset(y: float ? 4 : -6)

                // Connecting chevrons
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right").opacity(0.35)
                    Image(systemName: "chevron.right").opacity(0.65)
                    Image(systemName: "chevron.right").opacity(1.0)
                }
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.green)

                // Bootable USB Drive icon bubble
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(LinearGradient(colors: [.green.opacity(0.9), .mint.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 92, height: 92)
                        .shadow(color: .green.opacity(0.32), radius: 14, y: 8)
                    Image(systemName: "externaldrive.fill.badge.checkmark")
                        .font(.system(size: 40))
                        .foregroundStyle(.white)
                }
                .offset(y: float ? -5 : 4)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                float = true
            }
        }
    }
}

private struct WorkflowStageGraphic: View {
    let stepNumber: Int
    let icon: String
    let gradientColors: [Color]
    let title: String
    let description: String

    var body: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: gradientColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 68, height: 68)
                    .shadow(color: (gradientColors.first ?? .accentColor).opacity(0.3), radius: 8, y: 5)

                Image(systemName: icon)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 68, height: 68)

                Text("\(stepNumber)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 22, height: 22)
                    .background(Color(nsColor: .windowBackgroundColor), in: Circle())
                    .overlay(Circle().stroke(Color.secondary.opacity(0.25), lineWidth: 1))
                    .offset(x: 4, y: -2)
            }

            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.primary)

                Text(description)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct FlowConnectorArrow: View {
    var body: some View {
        Image(systemName: "arrow.right")
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(.secondary.opacity(0.45))
            .padding(.top, 26)
    }
}

private struct FeaturePill: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.secondary.opacity(0.09), in: Capsule())
    }
}
