// Headless check of the History button: showing a file's history starts differ with exactly that file. A windowless
// stand-in app records its arguments. Also draws the button row to the PNG named by the first argument, if any.
// Build: see probes/test.sh
import AppKit
import SwiftUI

private let launchTimeout: TimeInterval = 15
private let standInPlist = """
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.pannous.differ.stand-in</string>\
<key>CFBundleExecutable</key><string>record</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
"""

@main
enum HistoryButtonProbe {
    @MainActor static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("history-button-\(UUID().uuidString)")
        let standIn = folder.appendingPathComponent("StandIn.app"), record = folder.appendingPathComponent("arguments.txt")
        let executable = standIn.appendingPathComponent("Contents/MacOS/record")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: executable.deletingLastPathComponent(), withIntermediateDirectories: true)
        try standInPlist.write(to: standIn.appendingPathComponent("Contents/Info.plist"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\nprintf '%s\\n' \"$@\" > '\(record.path).part'; mv '\(record.path).part' '\(record.path)'\n"
            .write(to: executable, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)

        let file = folder.appendingPathComponent("my notes ü.md")
        Differ.showHistory(of: file, in: standIn)
        let deadline = Date(timeIntervalSinceNow: launchTimeout)
        while !FileManager.default.fileExists(atPath: record.path), Date() < deadline { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1)) }
        let arguments = (try? String(contentsOf: record, encoding: .utf8)) ?? "(not started)"
        let passed = arguments == file.path + "\n"
        print(passed ? "ok  " : "FAIL", "differ starts with the file:", arguments)

        if CommandLine.arguments.count > 1, let image = ImageRenderer(content: FileButtons(fileURL: file)).nsImage,
           let bitmap = image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)) {
            try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
        }
        exit(passed ? 0 : 1)
    }
}
