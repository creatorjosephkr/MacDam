import SwiftUI
import AppKit

enum SponsorAssetLoader {
    static func image(named fileName: String, isTemplate: Bool = false) -> NSImage? {
        var candidates: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("spon/\(fileName)"))
        }
        // Fallback for running via `swift run` during development
        let cwdURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("spon/\(fileName)")
        candidates.append(cwdURL)

        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                img.isTemplate = isTemplate
                return img
            }
        }
        return nil
    }
}

struct SponsorToolbarIcon: View {
    var body: some View {
        if let nsImage = SponsorAssetLoader.image(named: "spon.svg", isTemplate: true) {
            Image(nsImage: nsImage)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(Color.primary.opacity(0.85))
        } else {
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 15))
                .foregroundStyle(Color.primary.opacity(0.85))
        }
    }
}

struct SponsorModalView: View {
    let onClose: () -> Void

    private static let paypalURL = URL(string: "https://www.paypal.com/paypalme/tech1010?locale.x=ko_KR&country.x=KR")!

    @State private var accumulatedOffset: CGSize = .zero
    @State private var currentDrag: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture {
                    onClose()
                }

            VStack(spacing: 18) {
                // Header
                HStack {
                    HStack(spacing: 8) {
                        if let icon = SponsorAssetLoader.image(named: "spon.svg", isTemplate: true) {
                            Image(nsImage: icon)
                                .renderingMode(.template)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 22, height: 22)
                                .foregroundStyle(Color.accentColor)
                        }
                        Text("개발자 후원하기")
                            .font(.system(size: 20, weight: .bold))
                    }
                    Spacer()
                    Button {
                        onClose()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("닫기")
                }

                Text("MacDAM이 도움이 되셨다면 따뜻한 커피 한 잔으로 응원해 주세요.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Left: KakaoBank / Right: PayPal
                HStack(alignment: .top, spacing: 16) {
                    // KakaoBank
                    VStack(spacing: 10) {
                        Text("카카오뱅크 후원")
                            .font(.system(size: 16, weight: .bold))
                        if let kakaoImg = SponsorAssetLoader.image(named: "kakaobank.png") {
                            Image(nsImage: kakaoImg)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 210, maxHeight: 210)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                                )
                        } else {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.secondary.opacity(0.12))
                                .frame(width: 200, height: 200)
                                .overlay(Text("kakaobank.png"))
                        }
                        Text("QR 코드를 스캔해 주세요")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))

                    // PayPal
                    VStack(spacing: 10) {
                        Text("PayPal 후원")
                            .font(.system(size: 16, weight: .bold))

                        Button {
                            NSWorkspace.shared.open(Self.paypalURL)
                        } label: {
                            VStack(spacing: 12) {
                                if let paypalImg = SponsorAssetLoader.image(named: "paypal.png") {
                                    Image(nsImage: paypalImg)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxWidth: 190, maxHeight: 170)
                                } else {
                                    Image(systemName: "creditcard.fill")
                                        .font(.system(size: 48))
                                        .foregroundStyle(.blue)
                                }
                                Text("PayPal로 이동하기")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Color.blue, in: Capsule())
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        .buttonStyle(.plain)

                        Text("클릭하면 브라우저에서 열립니다")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22)
            .frame(width: 540)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.26), radius: 22, y: 10)
            .textSelection(.disabled)
            .offset(
                x: accumulatedOffset.width + currentDrag.width,
                y: accumulatedOffset.height + currentDrag.height
            )
            .gesture(
                DragGesture(minimumDistance: 2)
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
