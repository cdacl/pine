//
//  TerminalContentPaddingTests.swift
//  PineTests
//

import Testing
import AppKit
import ObjectiveC
import SwiftTerm
@testable import Pine

/// Regression tests for the terminal pane's content padding.
///
/// SwiftTerm derives cols/rows from the view frame and paints edge-to-edge, so
/// a pane-sized terminal view put the first and last glyph columns on the pane
/// border. `TerminalContainerView` now installs an inset frame for the terminal
/// view, and `TerminalPaneContent` paints the active scheme's background behind
/// the resulting band (never `draw(_:)` on the container, which hosts the
/// CAMetalLayer and would blank the surrounding SwiftUI panes).
@Suite("Terminal content padding")
struct TerminalContentPaddingTests {

    // MARK: - Regression guard

    @Test("the terminal container keeps NSView's own drawing")
    @MainActor
    func containerDoesNotOverrideDraw() {
        // `TerminalContainerView` hosts SwiftTerm's CAMetalLayer. An opaque
        // `draw(_:)` override here stops the enclosing SwiftUI detail column
        // from compositing and leaves the editor pane blank, so the padding
        // band color must keep coming from SwiftUI.
        let containerIMP = class_getMethodImplementation(
            TerminalContainerView.self,
            #selector(NSView.draw(_:))
        )
        let nsViewIMP = class_getMethodImplementation(
            NSView.self,
            #selector(NSView.draw(_:))
        )
        #expect(containerIMP == nsViewIMP,
                "Draw the padding band from SwiftUI, never from this view")
    }

    // MARK: - Geometry

    @Test("content frame insets the terminal view on every edge")
    @MainActor
    func contentFrameInsetsEveryEdge() {
        let bounds = NSRect(x: 0, y: 0, width: 800, height: 300)
        let frame = TerminalContainerView.terminalContentFrame(in: bounds)
        let padding = TerminalContainerView.contentPadding

        #expect(frame.minX == bounds.minX + padding.left)
        #expect(frame.minY == bounds.minY + padding.top)
        #expect(frame.width == bounds.width - padding.left - padding.right)
        #expect(frame.height == bounds.height - padding.top - padding.bottom)
        // The user-visible acceptance criterion: no edge of the grid touches
        // the pane border.
        #expect(frame.minX > bounds.minX)
        #expect(frame.minY > bounds.minY)
        #expect(frame.maxX < bounds.maxX)
        #expect(frame.maxY < bounds.maxY)
    }

    @Test("degenerate bounds clamp to a non-negative frame")
    @MainActor
    func degenerateBoundsClampToNonNegativeFrame() {
        let padding = TerminalContainerView.contentPadding
        let tiny = NSRect(
            x: 0,
            y: 0,
            width: padding.left + padding.right - 1,
            height: padding.top + padding.bottom - 1
        )
        let frame = TerminalContainerView.terminalContentFrame(in: tiny)
        #expect(frame.width == 0)
        #expect(frame.height == 0)

        let empty = TerminalContainerView.terminalContentFrame(in: .zero)
        #expect(empty.width == 0)
        #expect(empty.height == 0)
    }

    @Test("offset bounds keep the container origin")
    @MainActor
    func offsetBoundsKeepContainerOrigin() {
        let bounds = NSRect(x: 400, y: 120, width: 640, height: 240)
        let frame = TerminalContainerView.terminalContentFrame(in: bounds)
        let padding = TerminalContainerView.contentPadding
        #expect(frame.minX == bounds.minX + padding.left)
        #expect(frame.minY == bounds.minY + padding.top)
    }

    // MARK: - Container integration

    @Test("binding installs the padded frame and the interceptor keeps the full bounds")
    @MainActor
    func bindInstallsPaddedFrame() {
        let fixture = makeFixture(size: NSSize(width: 700, height: 420))
        defer { fixture.tearDown() }
        let container = fixture.container
        let tab = fixture.tab

        #expect(tab.terminalView.superview === container)
        #expect(tab.terminalView.frame == TerminalContainerView.terminalContentFrame(in: container.bounds))
        #expect(tab.terminalView.frame.width < container.bounds.width)
        #expect(tab.terminalView.frame.height < container.bounds.height)

        // Wheel handling must still cover the padding band, so the interceptor
        // is not inset with the terminal view.
        let interceptor = container.subviews.first { $0 is TerminalScrollInterceptor }
        #expect(interceptor?.frame == container.bounds)
    }

    @Test("layout keeps the padding after the pane resizes")
    @MainActor
    func layoutKeepsPaddingAfterResize() {
        let fixture = makeFixture(size: NSSize(width: 700, height: 420))
        defer { fixture.tearDown() }
        let container = fixture.container
        let padding = TerminalContainerView.contentPadding

        container.frame = NSRect(x: 0, y: 0, width: 520, height: 360)
        container.layout()

        let expected = TerminalContainerView.terminalContentFrame(in: container.bounds)
        #expect(fixture.tab.terminalView.frame == expected)
        #expect(fixture.tab.terminalView.frame.maxX <= container.bounds.maxX - padding.right + 0.001)
        #expect(fixture.tab.terminalView.frame.maxY <= container.bounds.maxY - padding.bottom + 0.001)
    }

    @Test("zero-bounds first pass uses the padded placeholder, then real bounds win")
    @MainActor
    func zeroBoundsPlaceholderIsAlsoPadded() {
        let fixture = makeFixture(size: .zero)
        defer { fixture.tearDown() }
        let container = fixture.container

        let placeholder = TerminalContainerView.terminalContentFrame(
            in: TerminalContainerView.defaultTerminalFrame
        )
        #expect(fixture.tab.terminalView.frame == placeholder)

        container.frame = NSRect(x: 0, y: 0, width: 900, height: 320)
        container.layout()
        #expect(fixture.tab.terminalView.frame == TerminalContainerView.terminalContentFrame(in: container.bounds))
    }

    // MARK: - Fixture

    private struct Fixture {
        let state: TerminalPaneState
        let container: TerminalContainerView
        let tab: TerminalTab

        @MainActor
        func tearDown() {
            tab.stop()
            container.removeFromSuperview()
        }
    }

    @MainActor
    private func makeFixture(size: NSSize) -> Fixture {
        let state = TerminalPaneState()
        let tab = state.addTab(workingDirectory: nil)
        state.activeTerminalID = tab.id
        let container = TerminalContainerView(
            frame: NSRect(origin: .zero, size: size)
        )
        // Mirrors `TerminalContentView.makeNSView`: bind first, then present
        // the active tab (bind alone leaves the view uninstalled).
        container.bind(to: state)
        container.showTab(tab)
        return Fixture(state: state, container: container, tab: tab)
    }
}
