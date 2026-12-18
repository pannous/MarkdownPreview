import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let markdownText = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)
}

struct MarkdownDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.markdownText]

    /// The bytes as read, so Duplicate / Save As write a copy; the document reverts on outside changes, keeping them current
    private let contents: Data

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.contents = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: contents)
    }
}

/// A viewer has nothing to show once its last window (or tab) is closed, so quit instead of idling in the Dock.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillFinishLaunching(_ notification: Notification) {
        SingleInstance.handOverIfAlreadyRunning()
        Tabs.preferAlways()
        Tabs.keepOnQuit()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Zoom.installKeyboardShortcuts()
        Folding.installKeyboardShortcuts()
        TabNavigation.installShortcuts()
    }
}

@main
struct MarkdownPreviewApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        DocumentGroup(viewing: MarkdownDocument.self) { file in
            if let fileURL = file.fileURL {
                MarkdownWebView(fileURL: fileURL)
                    .overlay(alignment: .topTrailing) { FileButtons(fileURL: fileURL) }
                    .frame(minWidth: 480, minHeight: 360)
            }
        }
        .defaultSize(width: 980, height: 1100)
        .commands {
            ZoomCommands()
            FoldingCommands()
        }
    }
}
