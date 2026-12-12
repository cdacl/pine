//
//  EditorWrappingWidthTests.swift
//  PineTests
//
//  Regression tests for the code editor's right edge: `GutterTextView`
//  shifts the text container right to make room for the line-number gutter,
//  and the wrapping width has to shrink by the same amount. Without that
//  compensation every wrapped line ends `gutterInset` points past the right
//  edge of the editor and is clipped by the enclosing clip view.
//

import Testing
import AppKit
@testable import Pine

@MainActor
struct EditorWrappingWidthTests {

    private static let gutter: CGFloat = 44
    private static let textViewWidth: CGFloat = 400

    private func makeTextView(
        text: String = String(repeating: "alpha bravo charlie delta echo ", count: 40),
        width: CGFloat = EditorWrappingWidthTests.textViewWidth
    ) -> GutterTextView {
        let textStorage = NSTextStorage(string: text)
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)
        let textContainer = NSTextContainer(
            containerSize: NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        )
        textContainer.lineFragmentPadding = 5
        layoutManager.addTextContainer(textContainer)
        let textView = GutterTextView(
            frame: NSRect(x: 0, y: 0, width: width, height: 600),
            textContainer: textContainer
        )
        textView.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.gutterInset = Self.gutter
        return textView
    }

    private func laidOutRightEdge(of textView: GutterTextView) throws -> CGFloat {
        let container = try #require(textView.textContainer)
        let layoutManager = try #require(textView.layoutManager)
        layoutManager.ensureLayout(for: container)
        return textView.textContainerOrigin.x + layoutManager.usedRect(for: container).maxX
    }

    // MARK: - Container width

    @Test func wrappedWidthSubtractsGutter() throws {
        let textView = makeTextView()
        textView.configureWordWrap(true)

        let container = try #require(textView.textContainer)
        let expected = Self.textViewWidth - Self.gutter - GutterTextView.trailingTextPadding
        #expect(container.containerSize.width == expected,
                "Wrapped container width must exclude the gutter and the trailing padding")
        #expect(container.widthTracksTextView == false,
                "Container width is owned by GutterTextView, not AppKit's frame tracking")
    }

    @Test func wrappingKeepsLayoutInsideBounds() throws {
        let textView = makeTextView()
        textView.configureWordWrap(true)

        let rightEdge = try laidOutRightEdge(of: textView)
        #expect(rightEdge <= textView.bounds.width,
                "Wrapped text ends at \(rightEdge) but the editor is only \(textView.bounds.width) wide")
    }

    @Test func gutterWidthChangeRewrapsInsideBounds() throws {
        let textView = makeTextView()
        textView.configureWordWrap(true)
        // The gutter grows when the file has more digits (LineNumberGutter.recomputeGutterWidth)
        textView.gutterInset = 72

        let container = try #require(textView.textContainer)
        let expected = Self.textViewWidth - 72 - GutterTextView.trailingTextPadding
        #expect(container.containerSize.width == expected)

        let rightEdge = try laidOutRightEdge(of: textView)
        #expect(rightEdge <= textView.bounds.width)
    }

    @Test func resizingUpdatesWrappedWidth() throws {
        let textView = makeTextView()
        textView.configureWordWrap(true)
        textView.setFrameSize(NSSize(width: 640, height: 600))

        let container = try #require(textView.textContainer)
        let expected = 640 - Self.gutter - GutterTextView.trailingTextPadding
        #expect(container.containerSize.width == expected)
    }

    @Test func preLayoutWidthDoesNotForceGlyphPerLineWrapping() throws {
        // `CodeEditorView` installs wrap while the scroll view is still
        // zero-sized, and later calls `ensureLayout` in the same turn. A single
        // positive point there lays the document out one glyph per line, so the
        // pre-layout width must stay at "no wrapping" (zero).
        let textView = makeTextView()
        textView.configureWordWrap(true)
        textView.setFrameSize(NSSize(width: 10, height: 600))

        let container = try #require(textView.textContainer)
        #expect(container.containerSize.width == 0,
                "A pane narrower than its gutter must not wrap at a 1 pt column")

        textView.setFrameSize(NSSize(width: 640, height: 600))
        let expected = 640 - Self.gutter - GutterTextView.trailingTextPadding
        #expect(container.containerSize.width == expected,
                "The first real frame applies the usable wrap width")
    }

    @Test func wrapDisabledLeavesContainerUnbounded() throws {
        let textView = makeTextView()
        textView.configureWordWrap(true)
        textView.configureWordWrap(false)

        let container = try #require(textView.textContainer)
        #expect(container.containerSize.width == CGFloat.greatestFiniteMagnitude,
                "Horizontal scrolling mode lays text out on one long line")
    }

    @Test func frameChangeWithoutWrapDoesNotMoveContainer() throws {
        // Views that never opt in via configureWordWrap(_:) (Markdown preview,
        // test fixtures) keep whatever container width their owner installed.
        let textView = makeTextView()
        textView.setFrameSize(NSSize(width: 700, height: 600))

        let container = try #require(textView.textContainer)
        #expect(container.containerSize.width == Self.textViewWidth,
                "Setting a frame alone must not change the container width")
    }
}
