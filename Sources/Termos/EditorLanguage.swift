import Foundation

enum EditorLanguage: Equatable {
    case plain
    case swift
    case ruby
    case python
    case javascript
    case typescript
    case json
    case yaml
    case shell
    case html
    case css
    case markdown

    static func detect(url: URL, text: String) -> Self {
        let name = url.lastPathComponent.lowercased()
        if name == "gemfile" || name.hasSuffix(".gemspec") { return .ruby }

        switch url.pathExtension.lowercased() {
        case "swift": return .swift
        case "rb", "rake": return .ruby
        case "py": return .python
        case "js", "jsx": return .javascript
        case "ts", "tsx": return .typescript
        case "json": return .json
        case "yml", "yaml": return .yaml
        case "sh", "bash", "zsh": return .shell
        case "html", "htm", "erb": return .html
        case "css": return .css
        case "md", "markdown", "mdown", "mkd": return .markdown
        default: return infer(from: text)
        }
    }

    private static func infer(from text: String) -> Self {
        let prefix = text.prefix(400)
        if prefix.contains("import SwiftUI") || prefix.contains("func ") { return .swift }
        if prefix.contains("def ") || prefix.contains("import ") { return .python }
        if prefix.contains("{") && prefix.contains(":") { return .json }
        return .plain
    }
}
