//
//  TerminalPaneContent.swift
//  Pine
//
//  Renders terminal tab bar + terminal view for a single terminal pane leaf.
//

import SwiftUI

/// Content view for a terminal pane leaf. Shows a tab bar with
/// terminal tabs and the active terminal's content.
struct TerminalPaneContent: View {
    let paneID: PaneID
    let terminalState: TerminalPaneState
    @Environment(PaneManager.self) private var paneManager
    @Environment(WorkspaceManager.self) private var workspace
    @Environment(ProjectManager.self) private var projectManager
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            TerminalPaneTabBar(
                paneID: paneID,
                terminalState: terminalState,
                workingDirectory: workspace.rootURL,
                projectManager: projectManager
            )
            TerminalSearchBarContainer(terminalState: terminalState)
            TerminalContentView(
                terminalPaneState: terminalState,
                canAttemptFocusRequest: { _ in
                    paneManager.activePaneID == paneID
                }
            )
        }
        // Matches the terminal's own background so the padding band around
        // the inset terminal view reads as part of the terminal surface.
        .background(Color(nsColor: TerminalThemeSettings.shared.currentScheme(
            isDarkAppearance: colorScheme == .dark
        ).backgroundColor()))
        .onAppear {
            terminalState.startTabs(workingDirectory: workspace.rootURL)
        }
        .modifier(TerminalSearchObserver(
            terminalState: terminalState,
            paneID: paneID
        ))
    }
}
