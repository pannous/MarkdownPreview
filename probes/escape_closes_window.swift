import AppKit
import MarkdownRenderer
import WebKit

private let probesDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
private let closeMessage = "closeWindow"
private let readinessAttempts = 100
private let escape = "document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }));"
/// (description, page script, close requests expected)
private let checks = [
    ("Escape with Contents collapsed asks to close the window", "panel.open = false; \(escape)", 1),
    ("Escape with Contents open only collapses it", "panel.open = true; \(escape) if (panel.open) throw 'still open';", 0),
    ("a second Escape then closes the window", "panel.open = true; \(escape) \(escape)", 1),
    ("other keys never close", "panel.open = false; document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));", 0),
]

private final class CloseCounter: NSObject, WKScriptMessageHandler {
    var count = 0
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) { count += 1 }
}

@main
enum EscapeClosesWindowProbe {
    @MainActor static func main() async throws {
        let script = try String(contentsOf: probesDirectory.appendingPathComponent("../App/folding.js"), encoding: .utf8)
        let counter = CloseCounter()
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        configuration.userContentController.add(counter, name: closeMessage)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 480, height: 360), configuration: configuration)
        webView.loadHTMLString(MarkdownRenderer.shared.renderPage(markdown: "# Heading\nText", baseDirectory: nil), baseURL: nil)
        for _ in 0..<readinessAttempts {
            if (try? await webView.evaluateJavaScript("!!document.querySelector('#table-of-contents')")) as? Bool == true { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        var failures = 0
        for (description, check, expected) in checks {
            counter.count = 0
            _ = try await webView.evaluateJavaScript("(() => { const panel = document.querySelector('#table-of-contents'); \(check) return true; })()")
            try await Task.sleep(for: .milliseconds(100)) // script messages arrive asynchronously
            let passed = counter.count == expected
            print("\(passed ? "ok  " : "FAIL") \(description)\(passed ? "" : " (\(counter.count) close requests)")")
            if !passed { failures += 1 }
        }
        exit(failures == 0 ? 0 : 1)
    }
}
