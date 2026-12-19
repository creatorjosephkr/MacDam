import SwiftUI
import AppKit
import macUSBCore

struct UpdateModalView: View {
    let release: AppReleaseInfo
    let currentVersion: String
    let onLater: () -> Void
    let onDownloadAndQuit: () -> Void

    @State private var accumulatedOffset: CGSize = .zero
    @State private var currentDrag: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                // Header
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.accentColor.opacity(0.16))
                            .frame(width: 48, height: 48)
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(Color.accentColor)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("새 버전 업데이트 알림")
                            .font(.system(size: 21, weight: .bold))
                        HStack(spacing: 6) {
                            Text("v\(currentVersion)")
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.secondary)
                            Text("v\(release.version)")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.accentColor, in: Capsule())
                        }
                    }

                    Spacer()

                    Button {
                        onLater()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("닫기")
                }

                // Release title
                HStack {
                    Text(release.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                    Spacer()
                }

                // Rendered Markdown release notes
                ScrollView(.vertical, showsIndicators: true) {
                    MarkdownContentView(markdown: release.body.isEmpty ? "업데이트 내역이 등록되지 않았습니다." : release.body)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 160, maxHeight: 280)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                )

                Text("다운로드 버튼을 누르면 브라우저에서 최신 릴리즈 페이지가 열리고 앱이 완전히 종료됩니다.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Actions
                HStack(spacing: 12) {
                    Button {
                        onLater()
                    } label: {
                        Text("나중에")
                            .font(.system(size: 15, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }
                    .controlSize(.large)
                    .keyboardShortcut(.cancelAction)

                    Spacer()

                    Button {
                        onDownloadAndQuit()
                    } label: {
                        Label("다운로드", systemImage: "arrow.down.to.line")
                            .font(.system(size: 16, weight: .bold))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(22)
            .frame(width: 560)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 24, y: 12)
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

private enum MarkdownBlock: Identifiable {
    case heading(id: Int, level: Int, text: String)
    case paragraph(id: Int, text: String)
    case bullet(id: Int, text: String)
    case numbered(id: Int, marker: String, text: String)
    case blockquote(id: Int, text: String)
    case codeBlock(id: Int, code: String)
    case divider(id: Int)

    var id: Int {
        switch self {
        case .heading(let id, _, _),
             .paragraph(let id, _),
             .bullet(let id, _),
             .numbered(let id, _, _),
             .blockquote(let id, _),
             .codeBlock(let id, _),
             .divider(let id):
            return id
        }
    }
}

private struct MarkdownContentView: View {
    let markdown: String

    private var blocks: [MarkdownBlock] {
        var result: [MarkdownBlock] = []
        let lines = markdown.components(separatedBy: .newlines)
        var inCode = false
        var codeBuffer: [String] = []
        var nextID = 0

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                if inCode {
                    result.append(.codeBlock(id: nextID, code: codeBuffer.joined(separator: "\n")))
                    nextID += 1
                    codeBuffer.removeAll()
                    inCode = false
                } else {
                    inCode = true
                }
                continue
            }

            if inCode {
                codeBuffer.append(rawLine)
                continue
            }

            if trimmed.isEmpty {
                continue
            }

            if trimmed == "---" || trimmed == "***" {
                result.append(.divider(id: nextID))
                nextID += 1
            } else if trimmed.hasPrefix("### ") {
                result.append(.heading(id: nextID, level: 3, text: String(trimmed.dropFirst(4))))
                nextID += 1
            } else if trimmed.hasPrefix("## ") {
                result.append(.heading(id: nextID, level: 2, text: String(trimmed.dropFirst(3))))
                nextID += 1
            } else if trimmed.hasPrefix("# ") {
                result.append(.heading(id: nextID, level: 1, text: String(trimmed.dropFirst(2))))
                nextID += 1
            } else if trimmed.hasPrefix("> ") {
                result.append(.blockquote(id: nextID, text: String(trimmed.dropFirst(2))))
                nextID += 1
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                result.append(.bullet(id: nextID, text: String(trimmed.dropFirst(2))))
                nextID += 1
            } else if let dotIdx = trimmed.firstIndex(of: "."),
                      let num = Int(trimmed[..<dotIdx]),
                      trimmed.index(after: dotIdx) < trimmed.endIndex,
                      trimmed[trimmed.index(after: dotIdx)] == " " {
                let textStart = trimmed.index(dotIdx, offsetBy: 2)
                result.append(.numbered(id: nextID, marker: "\(num).", text: String(trimmed[textStart...])))
                nextID += 1
            } else {
                result.append(.paragraph(id: nextID, text: trimmed))
                nextID += 1
            }
        }

        if inCode && !codeBuffer.isEmpty {
            result.append(.codeBlock(id: nextID, code: codeBuffer.joined(separator: "\n")))
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    Text(inlineMarkdown(text))
                        .font(.system(size: level == 1 ? 18 : (level == 2 ? 16 : 15), weight: .bold))
                        .foregroundStyle(.primary)
                        .padding(.top, level == 1 ? 4 : 6)

                case .paragraph(_, let text):
                    Text(inlineMarkdown(text))
                        .font(.system(size: 14))
                        .foregroundStyle(.primary)
                        .lineSpacing(3)

                case .bullet(_, let text):
                    HStack(alignment: .top, spacing: 7) {
                        Text("•")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color.accentColor)
                        Text(inlineMarkdown(text))
                            .font(.system(size: 14))
                            .foregroundStyle(.primary)
                            .lineSpacing(2)
                    }

                case .numbered(_, let marker, let text):
                    HStack(alignment: .top, spacing: 6) {
                        Text(marker)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                        Text(inlineMarkdown(text))
                            .font(.system(size: 14))
                            .foregroundStyle(.primary)
                            .lineSpacing(2)
                    }

                case .blockquote(_, let text):
                    HStack(alignment: .top, spacing: 10) {
                        Rectangle()
                            .fill(Color.accentColor.opacity(0.6))
                            .frame(width: 3)
                        Text(inlineMarkdown(text))
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                    }
                    .padding(.vertical, 3)

                case .codeBlock(_, let code):
                    Text(code)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(.primary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

                case .divider:
                    Divider()
                        .padding(.vertical, 3)
                }
            }
        }
    }

    private func inlineMarkdown(_ text: String) -> AttributedString {
        if let attr = try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return attr
        }
        return AttributedString(text)
    }
}
