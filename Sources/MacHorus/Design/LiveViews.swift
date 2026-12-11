// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 MacHorus contributors

import AppKit
import SwiftUI

/// Something that says when its values changed: the monitor after each
/// round, MacHorus' own usage after each refresh.
@MainActor
protocol LiveSource: AnyObject {
    func onPublish(owner: AnyObject, _ handler: @escaping @MainActor () -> Void)
    func removePublishHandler(owner: AnyObject)
}

extension SystemMonitorModel: LiveSource {}

/// A value that changes every sampling round, drawn by a small AppKit view
/// that redraws itself after each round. SwiftUI lays it out once and is
/// not involved when the text changes: with plain `Text`, every round
/// recomputed the page around it, which caused the CPU peaks with the
/// panel open (1.0.32). `text` and `color` are read outside SwiftUI's
/// observation, so reading monitor values there subscribes to nothing.
struct LiveText: NSViewRepresentable {
    let source: any LiveSource
    let font: NSFont
    var minimumScale: CGFloat = 1
    /// As wide as its text (like a Text with fixedSize): a wider value lays
    /// out again; otherwise as wide as offered.
    var hugsText = false
    let text: @MainActor () -> String
    var color: @MainActor () -> NSColor = { .labelColor }

    func makeNSView(context: Context) -> LiveTextView {
        let view = LiveTextView(source: source, font: font, minimumScale: minimumScale)
        view.hugsText = hugsText
        view.source = (text, color)
        view.refresh()
        return view
    }

    func updateNSView(_ view: LiveTextView, context: Context) {
        view.source = (text, color)
        view.refresh()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: LiveTextView, context: Context) -> CGSize? {
        // As wide as offered (the text is drawn from the leading edge, as a
        // Text in a leading stack sits), so a longer value never needs a new
        // layout; its natural width when asked for its ideal size.
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let width = nsView.hugsText ? min(nsView.naturalWidth, offered ?? .infinity) : offered ?? nsView.naturalWidth
        return CGSize(width: width, height: nsView.height(forWidth: width))
    }
}

final class LiveTextView: NSView {
    private weak var liveSource: (any LiveSource)?
    private let font: NSFont
    private let minimumScale: CGFloat
    var hugsText = false
    var source: (text: @MainActor () -> String, color: @MainActor () -> NSColor)?
    private var shown = ""
    private var shownColor: NSColor = .labelColor
    let lineHeight: CGFloat

    init(source: any LiveSource, font: NSFont, minimumScale: CGFloat) {
        liveSource = source
        self.font = font
        self.minimumScale = minimumScale
        lineHeight = ceil(NSLayoutManager().defaultLineHeight(for: font))
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    // VoiceOver reads the value as it reads a Text.
    override func accessibilityValue() -> Any? { shown }
    override func accessibilityLabel() -> String? { shown }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }

    var naturalWidth: CGFloat { ceil(attributed(shown, size: font.pointSize).size().width) }

    /// How much the text is shrunk to fit `width` (1 when it fits).
    private func scale(forWidth width: CGFloat) -> CGFloat {
        let natural = attributed(shown, size: font.pointSize).size().width
        guard natural > width, width > 0 else { return 1 }
        return max(minimumScale, width / natural)
    }

    /// Like Text with minimumScaleFactor: a shrunk line is lower, without
    /// the leading, so the value above it sits where it did with Text.
    func height(forWidth width: CGFloat) -> CGFloat {
        let scale = scale(forWidth: width)
        return scale == 1 ? lineHeight : ceil(scale * (font.ascender - font.descender))
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let liveSource else { return }
        if window != nil {
            liveSource.onPublish(owner: self) { [weak self] in self?.refresh() }
            refresh()
        } else {
            liveSource.removePublishHandler(owner: self)
        }
    }

    func refresh() {
        guard let source else { return }
        let text = source.text()
        let color = source.color()
        guard text != shown || color != shownColor else { return }
        shown = text
        shownColor = color
        needsDisplay = true
        // Only when a longer or shorter value changes how much it shrinks,
        // or, hugging its text, when the text's width changes.
        if hugsText, naturalWidth != bounds.width {
            invalidateIntrinsicContentSize()
        } else if bounds.width > 0, height(forWidth: bounds.width) != bounds.height {
            invalidateIntrinsicContentSize()
        }
    }

    private func attributed(_ text: String, size: CGFloat) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        return NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont(descriptor: font.fontDescriptor, size: size) ?? font, .foregroundColor: shownColor,
                .paragraphStyle: paragraph,
            ])
    }

    // The text is drawn once into an image that the layer keeps. SwiftUI
    // takes a view out of the window while it is scrolled away and puts it
    // back when it returns; AppKit then asks for the layer again, and
    // drawing the text anew each time cost 7 % of the CPU of a fast scroll
    // (1.0.32). The image is reused as long as nothing it shows changed.
    override var wantsUpdateLayer: Bool { true }

    private struct RenderKey: Equatable {
        let text: String
        let color: NSColor
        let size: CGSize
        let scale: CGFloat
        let appearance: NSAppearance.Name
    }

    private var renderedKey: RenderKey?
    private var renderedImage: CGImage?

    override func updateLayer() {
        guard let layer else { return }
        let scale = window?.backingScaleFactor ?? layer.contentsScale
        let key = RenderKey(
            text: shown, color: shownColor, size: bounds.size, scale: scale, appearance: effectiveAppearance.name)
        if key != renderedKey {
            renderedImage = render(scale: scale)
            renderedKey = key
        }
        layer.contentsScale = scale
        layer.contentsGravity = .resize
        layer.contents = renderedImage
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        let changed = newSize != frame.size
        super.setFrameSize(newSize)
        if changed { needsDisplay = true }
    }

    private func render(scale: CGFloat) -> CGImage? {
        let width = Int((bounds.width * scale).rounded(.up))
        let height = Int((bounds.height * scale).rounded(.up))
        guard width > 0, height > 0,
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        // Flipped like the view, in points.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        effectiveAppearance.performAsCurrentDrawingAppearance { draw(bounds) }
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }

    override func draw(_ dirtyRect: NSRect) {
        // Shrinks down to the minimum scale before it truncates, like
        // Text with minimumScaleFactor; the baseline sits where Text puts it.
        let string = attributed(shown, size: font.pointSize * scale(forWidth: bounds.width))
        string.draw(with: bounds, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}

/// A history chart that redraws itself after each round, like `LiveText`.
struct LiveSparkline: NSViewRepresentable {
    let source: any LiveSource
    var color: NSColor = NSColor(Theme.lapis)
    var capacity = SystemMonitorModel.historyLength
    let values: @MainActor () -> [Double]

    func makeNSView(context: Context) -> LiveSparklineView {
        let view = LiveSparklineView()
        view.liveSource = source
        view.source = values
        view.chartColor = color
        view.chartCapacity = capacity
        view.refresh()
        return view
    }

    func updateNSView(_ view: LiveSparklineView, context: Context) {
        view.source = values
        view.chartColor = color
        view.chartCapacity = capacity
        view.refresh()
    }
}

final class LiveSparklineView: SparklineView {
    weak var liveSource: (any LiveSource)?
    var source: (@MainActor () -> [Double])?
    var chartColor = NSColor(Theme.lapis)
    var chartCapacity = SystemMonitorModel.historyLength

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let liveSource else { return }
        if window != nil {
            liveSource.onPublish(owner: self) { [weak self] in self?.refresh() }
            refresh()
        } else {
            liveSource.removePublishHandler(owner: self)
        }
    }

    func refresh() {
        guard let source else { return }
        update(values: source(), color: chartColor, capacity: chartCapacity)
    }
}

/// Fonts of the live values, matching the SwiftUI ones they replace.
@MainActor
enum LiveFont {
    /// `.system(size:weight:design: .rounded)` with `.monospacedDigit()`.
    static func roundedValue(_ size: CGFloat) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: .semibold)
        let rounded = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
        let monospaced = rounded.addingAttributes([
            .featureSettings: [
                [
                    NSFontDescriptor.FeatureKey.typeIdentifier: kNumberSpacingType,
                    NSFontDescriptor.FeatureKey.selectorIdentifier: kMonospacedNumbersSelector,
                ]
            ]
        ])
        return NSFont(descriptor: monospaced, size: size) ?? base
    }

    static let caption = NSFont.preferredFont(forTextStyle: .caption1)
    /// `.caption.weight(.medium)` with `.monospacedDigit()`.
    static let captionMediumDigits: NSFont = {
        let size = NSFont.preferredFont(forTextStyle: .caption1).pointSize
        return NSFont.monospacedDigitSystemFont(ofSize: size, weight: .medium)
    }()
    static let caption2 = NSFont.preferredFont(forTextStyle: .caption2)
}
