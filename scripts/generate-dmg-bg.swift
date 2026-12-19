import AppKit
import CoreGraphics

let outPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "/Volumes/work/code/macUSB/Resources/dmg-background.png"

// Render at 1x 760x480 logical points for Finder DMG background accuracy.
let width: CGFloat = 760
let height: CGFloat = 480

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(width),
    pixelsHigh: Int(height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
rep.size = NSSize(width: width, height: height)

NSGraphicsContext.saveGraphicsState()
let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = nsCtx
let ctx = nsCtx.cgContext

// Golden Gate sunset gradient (matches AppIcon theme)
let colors = [
    CGColor(red: 0.14, green: 0.17, blue: 0.34, alpha: 1.0), // twilight navy (top)
    CGColor(red: 0.62, green: 0.25, blue: 0.27, alpha: 1.0), // Golden Gate vermilion
    CGColor(red: 0.90, green: 0.45, blue: 0.27, alpha: 1.0), // warm coral
    CGColor(red: 0.95, green: 0.67, blue: 0.34, alpha: 1.0)  // golden amber (bottom)
] as CFArray
let locations: [CGFloat] = [0.0, 0.46, 0.78, 1.0]
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations)!
// CoreGraphics origin is bottom-left, so draw from top (height) to bottom (0)
ctx.drawLinearGradient(
    gradient,
    start: CGPoint(x: 0, y: height),
    end: CGPoint(x: width * 0.2, y: 0),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// Subtle soft radial highlight behind icon drop zone
let glowColors = [
    CGColor(red: 1, green: 1, blue: 1, alpha: 0.14),
    CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
] as CFArray
let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0, 1])!
ctx.drawRadialGradient(
    glow,
    startCenter: CGPoint(x: width / 2, y: 265),
    startRadius: 0,
    endCenter: CGPoint(x: width / 2, y: 265),
    endRadius: 270,
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// Top subtle frosted header bar
let headerRect = CGRect(x: 28, y: height - 104, width: width - 56, height: 76)
let headerPath = CGPath(roundedRect: headerRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
ctx.addPath(headerPath)
ctx.setFillColor(CGColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 0.48))
ctx.fillPath()
ctx.addPath(headerPath)
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
ctx.setLineWidth(1)
ctx.strokePath()

// Helper to draw centered attributed text
func drawText(_ text: String, rect: CGRect, font: NSFont, color: NSColor, alignment: NSTextAlignment = .center) {
    let style = NSMutableParagraphStyle()
    style.alignment = alignment
    style.lineSpacing = 3
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: style
    ]
    NSAttributedString(string: text, attributes: attrs).draw(in: rect)
}

// Header Title & Purpose
drawText(
    "맥담 (MacDam)  v1.0.0",
    rect: CGRect(x: 40, y: height - 70, width: width - 80, height: 32),
    font: NSFont.systemFont(ofSize: 24, weight: .bold),
    color: .white
)
drawText(
    "macOS 전용  ·  부팅 가능한 macOS 설치 USB 디스크 제작 도구",
    rect: CGRect(x: 40, y: height - 95, width: width - 80, height: 22),
    font: NSFont.systemFont(ofSize: 13.5, weight: .medium),
    color: NSColor(white: 1.0, alpha: 0.88)
)

// Center drag-and-drop arrow between left app icon (195, 252) and right Applications icon (565, 252)
let arrowY: CGFloat = 252
ctx.saveGState()
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.88))
ctx.setLineWidth(4.0)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.setLineDash(phase: 0, lengths: [9, 8])
ctx.move(to: CGPoint(x: 315, y: arrowY))
ctx.addLine(to: CGPoint(x: 432, y: arrowY))
ctx.strokePath()

ctx.setLineDash(phase: 0, lengths: [])
ctx.move(to: CGPoint(x: 420, y: arrowY + 14))
ctx.addLine(to: CGPoint(x: 444, y: arrowY))
ctx.addLine(to: CGPoint(x: 420, y: arrowY - 14))
ctx.strokePath()
ctx.restoreGState()

drawText(
    "드래그하여 설치",
    rect: CGRect(x: 300, y: arrowY - 38, width: 160, height: 20),
    font: NSFont.systemFont(ofSize: 12.5, weight: .semibold),
    color: NSColor(white: 1.0, alpha: 0.9)
)

// Bottom frosted guide card (install + Gatekeeper note)
let cardRect = CGRect(x: 28, y: 24, width: width - 56, height: 102)
let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
ctx.addPath(cardPath)
ctx.setFillColor(CGColor(red: 0.06, green: 0.07, blue: 0.13, alpha: 0.60))
ctx.fillPath()
ctx.addPath(cardPath)
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.20))
ctx.setLineWidth(1)
ctx.strokePath()

drawText(
    "① 설치 방법:  맥담 아이콘을 오른쪽 Applications 폴더로 드래그하세요.",
    rect: CGRect(x: 48, y: 88, width: width - 96, height: 22),
    font: NSFont.systemFont(ofSize: 13.5, weight: .bold),
    color: .white,
    alignment: .left
)
drawText(
    "② 처음 실행 차단 시:  개발자 미등록 앱이라 경고가 표시될 수 있습니다.",
    rect: CGRect(x: 48, y: 63, width: width - 96, height: 20),
    font: NSFont.systemFont(ofSize: 12.5, weight: .semibold),
    color: NSColor(red: 1.0, green: 0.87, blue: 0.56, alpha: 1.0),
    alignment: .left
)
drawText(
    "    시스템 설정 → 개인정보 보호 및 보안 → '확인 없이 열기'를 누르거나,  터미널에서 아래 명령어를 실행하세요:",
    rect: CGRect(x: 48, y: 46, width: width - 96, height: 18),
    font: NSFont.systemFont(ofSize: 11.5, weight: .regular),
    color: NSColor(white: 1.0, alpha: 0.86),
    alignment: .left
)
drawText(
    "    xattr -cr /Applications/MacDam.app",
    rect: CGRect(x: 48, y: 27, width: width - 96, height: 18),
    font: NSFont.monospacedSystemFont(ofSize: 11.5, weight: .bold),
    color: NSColor(red: 0.56, green: 1.0, blue: 0.72, alpha: 1.0),
    alignment: .left
)

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outPath))
print("Generated DMG background: \(outPath)")
