import AppKit
import SwiftUI
import MarkdownRenderer

/// First installed editor wins; override with `defaults write com.pannous.MarkdownPreview editorBundleIdentifier <bundle id>`.
private let editorOverrideKey = "editorBundleIdentifier"
/// Keeps the button clear of the web view's overlay scroller.
private let scrollerClearance: CGFloat = 20
private let preferredEditorBundleIdentifiers = ["com.sublimetext.4", "com.sublimetext.3", "com.microsoft.VSCode", "com.apple.TextEdit"]
private let differBundleIdentifier = "com.pannous.differ.app"
/// The editor's command line tool, which opens a path not on disk yet as a new, unsaved file
private let commandLineTools = ["com.sublimetext.4": "Contents/SharedSupport/bin/subl", "com.sublimetext.3": "Contents/SharedSupport/bin/subl",
                                "com.microsoft.VSCode": "Contents/Resources/app/bin/code"]

enum Editor {
    static var applicationURL: URL? {
        let override = UserDefaults.standard.string(forKey: editorOverrideKey)
        return ([override].compactMap { $0 } + preferredEditorBundleIdentifiers)
            .lazy.compactMap(NSWorkspace.shared.urlForApplication(withBundleIdentifier:)).first
    }

    static var name: String { applicationURL.map { FileManager.default.displayName(atPath: $0.path) } ?? "editor" }

    static func open(_ fileURL: URL) {
        guard let applicationURL else { return NSSound.beep() }
        NSWorkspace.shared.open([fileURL], withApplicationAt: applicationURL, configuration: NSWorkspace.OpenConfiguration())
    }

    /// A file that does not exist yet as an unsaved file of the editor; false when the editor has no command line tool
    static func openNew(_ fileURL: URL) throws -> Bool {
        guard let applicationURL, let identifier = Bundle(url: applicationURL)?.bundleIdentifier,
              let tool = commandLineTools[identifier] else { return false }
        try Process.run(applicationURL.appendingPathComponent(tool), arguments: [fileURL.path])
        return true
    }
}

/// Small floating button (and ⌘E) that opens the previewed file in the text editor.
struct EditButton: View {
    let fileURL: URL

    var body: some View {
        Button { Editor.open(fileURL) } label: { Label("Edit", systemImage: "square.and.pencil") }
            .keyboardShortcut("e")
            .help("Edit in \(Editor.name) (⌘E)")
            .floating()
    }
}

/// The differ app shows the git history of one file, a diff at a time.
enum Differ {
    static var applicationURL: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: differBundleIdentifier) }

    /// Starts a new instance per file: a running differ keeps showing the file it was started with
    static func showHistory(of fileURL: URL, in applicationURL: URL) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = [fileURL.path]
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: applicationURL, configuration: configuration) { _, error in
            guard let error else { return }
            DispatchQueue.main.async { NSAlert(error: error).runModal() }
        }
    }
}

/// History (⌘⌥⇧D, as in Sublime Text) shows the file's git history; absent when differ is not installed.
struct HistoryButton: View {
    let fileURL: URL

    var body: some View {
        if let differ = Differ.applicationURL {
            Button { Differ.showHistory(of: fileURL, in: differ) } label: { Label("History", systemImage: "clock.arrow.circlepath") }
                .keyboardShortcut("d", modifiers: [.command, .option, .shift])
                .help("Show the file's git history in differ (⌘⌥⇧D)")
                .floating()
        }
    }
}

/// Fix (⌘⇧L) rewrites the file so every newline inside a paragraph becomes a hard line break and LaTeX becomes Unicode
/// (`\(\lambda x\)`, `\alpha` → λx, α); live reload shows the result.
struct FixLineBreaksButton: View {
    let fileURL: URL

    var body: some View {
        Button { LineBreaks.fix(fileURL, also: LatexMath.converted) } label: { Label("Fix", systemImage: "text.append") }
            .keyboardShortcut("l", modifiers: [.command, .shift])
            .help("Add two trailing spaces so every newline shows as a line break, and turn LaTeX into Unicode (⌘⇧L)")
            .floating()
    }
}

/// The buttons floating over the top right corner of the page.
struct FileButtons: View {
    let fileURL: URL

    var body: some View {
        HStack {
            HistoryButton(fileURL: fileURL)
            FixLineBreaksButton(fileURL: fileURL)
            EditButton(fileURL: fileURL)
        }
        .padding(12)
        .padding(.trailing, scrollerClearance)
    }
}

private extension View {
    func floating() -> some View {
        buttonStyle(.bordered).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
    }
}
