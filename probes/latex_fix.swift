// Headless check of Renderer/LatexMath.swift: the Fix button's LaTeX step. Build: see probes/test.sh
import Foundation
import MarkdownRenderer

@main
enum LatexFixProbe {
    static var failures = 0

    static func expect(_ description: String, _ input: String, _ expected: String) {
        let output = LatexMath.converted(input)
        print(output == expected ? "ok  " : "FAIL", description)
        if output != expected { failures += 1; print("  got:\n\(output.debugDescription)\n  expected:\n\(expected.debugDescription)") }
    }

    static func main() {
        expect("inline math", #"\(\lambda(x:A).\ t(x)\) Function construction"#, "λ(x:A). t(x) Function construction")
        expect("display math over lines", "$$\n\\Pi(x:A).\\ B(x)\n$$", "\nΠ(x:A). B(x)\n")
        expect("bare commands with their arguments", #"from \alpha to \omega, \mathbb{N}, \frac{a}{b}"#, "from α to ω, ℕ, a/b")
        expect("unknown commands and escapes stay", #"\foo \* \\alpha"#, #"\foo \* \\alpha"#)
        expect("single dollars stay", "costs $5 and $10", "costs $5 and $10")
        expect("code spans stay", "`\\alpha` and \\alpha", "`\\alpha` and α")
        expect("fenced code stays", "```\n\\(\\alpha\\)\n```\n\\beta", "```\n\\(\\alpha\\)\n```\nβ")
        exit(failures == 0 ? 0 : 1)
    }
}
