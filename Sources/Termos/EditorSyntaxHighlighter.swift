import AppKit

final class EditorSyntaxHighlighter {
    private let language: EditorLanguage
    private let theme: EditorAppearance.Theme

    init(language: EditorLanguage, theme: EditorAppearance.Theme) {
        self.language = language
        self.theme = theme
    }

    func apply(to storage: NSTextStorage) {
        let fullRange = NSRange(location: 0, length: storage.length)
        storage.setAttributes([
            .font: EditorAppearance.font,
            .foregroundColor: theme.text
        ], range: fullRange)

        for token in tokens {
            let expression = try? NSRegularExpression(pattern: token.pattern, options: token.options)
            expression?.enumerateMatches(in: storage.string, range: fullRange) { match, _, _ in
                guard let range = match?.range else { return }
                storage.addAttribute(.foregroundColor, value: token.color, range: range)
                if token.bold {
                    storage.addAttribute(.font, value: NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold), range: range)
                }
            }
        }
    }

    private struct Token {
        let pattern: String
        let color: NSColor
        let options: NSRegularExpression.Options
        let bold: Bool

        init(_ pattern: String, _ color: NSColor, options: NSRegularExpression.Options = [], bold: Bool = false) {
            self.pattern = pattern
            self.color = color
            self.options = options
            self.bold = bold
        }
    }

    private var tokens: [Token] {
        let keywords: String
        switch language {
        case .swift:
            keywords = "actor|as|async|await|break|case|catch|class|continue|defer|do|else|enum|extension|fallthrough|for|func|guard|if|import|in|init|inout|is|let|macro|nil|operator|private|protocol|public|repeat|required|return|self|some|static|struct|subscript|switch|throws|try|typealias|var|where|while"
        case .ruby:
            keywords = "alias|begin|break|case|class|def|defined|do|else|elsif|end|ensure|false|for|if|in|module|next|nil|not|or|redo|rescue|retry|return|self|super|then|true|undef|unless|until|when|while|yield"
        case .python:
            keywords = "and|as|assert|async|await|break|case|class|continue|def|del|elif|else|except|False|finally|for|from|global|if|import|in|is|lambda|match|None|nonlocal|not|or|pass|raise|return|True|try|type|while|with|yield"
        default:
            keywords = "as|async|await|break|case|catch|class|const|continue|default|defer|else|export|extends|false|for|from|function|if|import|in|let|new|null|return|switch|throw|true|try|type|var|while"
        }

        var result = [
            Token(#"//.*$"#, theme.comments, options: .anchorsMatchLines),
            Token(#"#.*$"#, theme.comments, options: .anchorsMatchLines),
            Token(#"/\*[\s\S]*?\*/"#, theme.comments),
            Token(#""(?:\\.|[^"\\])*""#, theme.strings),
            Token(#"'(?:\\.|[^'\\])*'"#, theme.strings),
            Token(#"\b\d+(?:\.\d+)?\b"#, theme.numbers),
            Token(#"\b[A-Z][A-Za-z0-9_]*\b"#, theme.types),
            Token(#"\b(?:\#(keywords))\b"#.replacingOccurrences(of: "#", with: ""), theme.keywords, bold: true)
        ]

        if language == .html || language == .css {
            result.append(Token(#"</?[A-Za-z][A-Za-z0-9-]*"#, theme.commands))
        }
        if language == .ruby || language == .shell {
            result.append(Token(#"\b[A-Za-z_][A-Za-z0-9_]*(?=\s*=)"#, theme.variables))
        }
        return result
    }
}
