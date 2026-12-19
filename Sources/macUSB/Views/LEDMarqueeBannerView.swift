import SwiftUI

struct LEDMarqueeBannerView: View {
    private let messages: [(tag: String, text: String)] = [
        ("BOOT • APPLE SILICON", "Apple Silicon(M1 이상) 맥: 전원 버튼을 길게 눌러 '시동 옵션'이 나타나면 설치 USB를 선택하세요."),
        ("BOOT • INTEL MAC", "Intel 맥: 전원 켠 직후 Option(⌥) 키를 길게 눌러 부팅 디스크 선택 화면에서 선택하세요. (T2 칩 맥은 외부 미디어 시동 허용 필요)"),
        ("ABOUT • 맥담(MacDam)", "Mac OS의 '맥' + 담다의 '담' — Apple 공식 도구를 활용해 쉽고 안전하게 부팅 USB를 만드는 무료 오픈소스 도구(출처 표기 시 수정·배포 자유)."),
        ("DEV • 크리에이터 요셉", "개발자: 크리에이터 요셉  |  이메일: creatorjospeh@kakao.com  |  GitHub: github.com/creatorjosephkr/MacDam  |  블로그: blog.naver.com/josephk1010"),
        ("USB CAPACITY", "권장 USB 메모리 용량: 32GB ~ 64GB  |  안전을 위해 내장/시스템 디스크와 64GB 이상 대용량 드라이브는 자동 제외됩니다."),
        ("LATEST macOS INFO", "macOS 27 Golden Gate는 Apple Silicon 전용(Intel Mac 미지원)입니다. Intel Mac은 Sequoia(15) 또는 Sonoma(14) 버전을 권장합니다."),
        ("NOTICE", "디스크 제작 중에는 Mac 절전 모드가 자동으로 방지됩니다. 완료 메시지가 표시될 때까지 USB를 절대 분리하지 마세요.")
    ]

    @State private var currentIndex: Int = 0
    @State private var scrollOffset: CGFloat = 0
    @State private var textWidth: CGFloat = 700
    @State private var containerWidth: CGFloat = 780
    @State private var loopToken: Int = 0

    private let ledGreen = Color(red: 0.22, green: 1.0, blue: 0.36)
    private let ledDimGreen = Color(red: 0.14, green: 0.72, blue: 0.26)

    var body: some View {
        let entry = messages[currentIndex]

        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                // Pure black housing
                Color.black

                // Subtle dark-gray LED dot-matrix grid background
                Canvas { context, size in
                    let spacing: CGFloat = 6
                    let radius: CGFloat = 1.25
                    let dotColor = Color(white: 0.16)
                    var y: CGFloat = 3
                    while y < size.height {
                        var x: CGFloat = 3
                        while x < size.width {
                            let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                            context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                            x += spacing
                        }
                        y += spacing
                    }
                }

                // Scrolling LED green text
                GeometryReader { geo in
                    HStack(spacing: 16) {
                        Text("[\(entry.tag)]")
                            .font(.system(size: 16, weight: .black, design: .monospaced))
                            .foregroundStyle(ledDimGreen)

                        Text(entry.text)
                            .font(.system(size: 17, weight: .bold, design: .monospaced))
                            .foregroundStyle(ledGreen)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .background(
                        GeometryReader { textGeo in
                            Color.clear
                                .onAppear {
                                    textWidth = textGeo.size.width
                                    containerWidth = geo.size.width
                                }
                                .onChange(of: currentIndex) { _, _ in
                                    textWidth = textGeo.size.width
                                    containerWidth = geo.size.width
                                }
                        }
                    )
                    .offset(x: scrollOffset, y: (geo.size.height - 22) / 2)
                    .onAppear {
                        containerWidth = geo.size.width
                        startScrollLoop()
                    }
                }
                .clipped()

                // Scanline / glass overlay vignette
                LinearGradient(
                    colors: [Color.black.opacity(0.45), Color.clear, Color.clear, Color.black.opacity(0.45)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .allowsHitTesting(false)
            }
            .frame(height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(white: 0.25), lineWidth: 2)
            )
            .overlay(
                // Tiny top/bottom indicator bar inside the LED bezel
                HStack {
                    Text("\(currentIndex + 1) / \(messages.count)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(ledDimGreen.opacity(0.8))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                    Spacer()
                    Text("클릭하여 다음 안내 보기 ▸")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color(white: 0.45))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                }
                .allowsHitTesting(false),
                alignment: .bottom
            )
        }
        .contentShape(Rectangle())
        .onTapGesture {
            advanceMessage()
        }
        .onDisappear {
            loopToken += 1
        }
        .help("클릭하면 다음 안내 문구로 넘어갑니다")
    }

    private func startScrollLoop() {
        loopToken += 1
        let activeToken = loopToken
        scrollOffset = containerWidth
        let totalDistance = containerWidth + max(textWidth, 500)
        let speed: Double = 78.0 // points per second
        let duration = Double(totalDistance) / speed

        withAnimation(.linear(duration: duration)) {
            scrollOffset = -max(textWidth, 500)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            guard loopToken == activeToken else { return }
            advanceMessage()
        }
    }

    private func advanceMessage() {
        loopToken += 1
        let activeToken = loopToken
        currentIndex = (currentIndex + 1) % messages.count
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard loopToken == activeToken else { return }
            startScrollLoop()
        }
    }
}
