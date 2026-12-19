import SwiftUI
import AppKit

struct PrivacyPolicyModalView: View {
    let onClose: () -> Void

    @State private var accumulatedOffset: CGSize = .zero
    @State private var currentDrag: CGSize = .zero

    private let policyBody = "MacDAM은 사용자의 macOS 기기 내부에서만 동작하며, 어떠한 개인정보나 사용 기록도 수집·저장하거나 개발자 서버 및 제3자에게 전송하지 않습니다.\n\n따라서 별도의 세부 개인정보 처리 방침을 고지하지 않습니다."

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture {
                    onClose()
                }

            VStack(spacing: 18) {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: "hand.raised.shield.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Color.accentColor)
                        Text("개인정보처리방침")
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

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.green)
                        Text("개인정보를 수집하거나 외부 서버로 전송하지 않습니다.")
                            .font(.system(size: 16, weight: .bold))
                    }

                    JustifiedTextView(
                        text: policyBody,
                        fontSize: 14,
                        lineSpacing: 4,
                        color: .secondaryLabelColor
                    )
                    .frame(height: 92)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

                HStack {
                    Spacer()
                    Button {
                        onClose()
                    } label: {
                        Text("확인")
                            .font(.system(size: 15, weight: .bold))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
            .padding(22)
            .frame(width: 480)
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

private struct JustifiedTextView: NSViewRepresentable {
    let text: String
    let fontSize: CGFloat
    let lineSpacing: CGFloat
    let color: NSColor

    func makeNSView(context: Context) -> NSTextView {
        let tv = NSTextView()
        tv.isEditable = false
        tv.isSelectable = false
        tv.drawsBackground = false
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = true
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        return tv
    }

    func updateNSView(_ nsView: NSTextView, context: Context) {
        let style = NSMutableParagraphStyle()
        style.alignment = .justified
        style.lineSpacing = lineSpacing
        style.lineBreakMode = .byWordWrapping

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize),
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        nsView.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: attrs))
    }
}
