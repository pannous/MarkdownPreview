import Foundation
import Uniscript

private let codeFences = ["```", "~~~"]
/// display and inline math, whose LaTeX becomes Unicode as a whole; a single `$` is too ambiguous ("$5 and $10")
private let mathSpan = try! NSRegularExpression(pattern: #"\\\((.+?)\\\)|\\\[(.+?)\\\]|\$\$(.+?)\$\$"#, options: .dotMatchesLineSeparators)
/// a bare command outside math (`\alpha`, `\mathbb{N}`) with its arguments; a doubled backslash is an escaped one
private let bareCommand = try! NSRegularExpression(pattern: #"(?<!\\)\\[A-Za-z]+(\{[^{}\n]*\})*"#)
/// inline code: a run of backticks up to the same run
private let codeSpan = try! NSRegularExpression(pattern: "(`+)[\\s\\S]*?\\1")

/// Fix's LaTeX step: math in `\( \)`, `\[ \]` and `$$ $$` becomes Unicode (`\(\lambda x.\ t\)` → λx. t), and so does a
/// bare command naming an entity (`\alpha` → α). Code, single `$`, Markdown escapes (`\*`) and unknown commands stay.
public enum LatexMath {
    public static func converted(_ markdown: String) -> String {
        var out: [String] = []
        var prose: [String] = []
        var insideFence = false
        func flushProse() {
            if !prose.isEmpty { out.append(outsideCodeSpans(prose.joined(separator: "\n"))) }
            prose = []
        }
        for line in markdown.components(separatedBy: "\n") {
            let isFence = codeFences.contains { line.trimmingCharacters(in: .whitespaces).hasPrefix($0) }
            if isFence || insideFence {
                flushProse()
                out.append(line)
                if isFence { insideFence.toggle() }
            } else {
                prose.append(line)
            }
        }
        flushProse()
        return out.joined(separator: "\n")
    }

    private static func outsideCodeSpans(_ text: String) -> String {
        replacing(codeSpan, in: text, keepMatches: true) { converted(bareCommandsIn: converted(mathIn: $0)) }
    }

    private static func converted(mathIn text: String) -> String {
        replacing(mathSpan, in: text) { Uniscript.fromLatex($0).text }
    }

    /// only a command that converts without warning: `\foo` and Markdown's `\*` stay
    private static func converted(bareCommandsIn text: String) -> String {
        replacing(bareCommand, in: text) { command in
            let (unicode, warnings) = Uniscript.fromLatex(command)
            return warnings.isEmpty && !unicode.isEmpty ? unicode : command
        }
    }

    /// Each match of the pattern transformed; or, `keepMatches`, the matches kept and the text between them transformed
    private static func replacing(_ pattern: NSRegularExpression, in text: String, keepMatches: Bool = false, _ transform: (String) -> String) -> String {
        let whole = text as NSString
        var out = ""
        var position = 0
        for match in pattern.matches(in: text, range: NSRange(location: 0, length: whole.length)) {
            let between = whole.substring(with: NSRange(location: position, length: match.range.location - position))
            let matched = whole.substring(with: match.range)
            out += keepMatches ? transform(between) + matched : between + transform(matched)
            position = match.range.location + match.range.length
        }
        let rest = whole.substring(from: position)
        return out + (keepMatches ? transform(rest) : rest)
    }
}
