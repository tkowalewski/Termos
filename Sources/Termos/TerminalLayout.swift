import Foundation
import Yams

struct TerminalLayout: Decodable {
    let name: String
    let commands: [String]

    init(name: String, commands: [String]) throws {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw TerminalLayoutError.emptyName }
        guard !commands.isEmpty, commands.count <= TerminalSession.maximumPaneCount else {
            throw TerminalLayoutError.invalidCommandCount(name: trimmedName)
        }

        self.name = trimmedName
        self.commands = commands.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard self.commands.allSatisfy({ !$0.isEmpty }) else {
            throw TerminalLayoutError.emptyCommand(name: trimmedName)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            name: container.decode(String.self, forKey: .name),
            commands: container.decode([String].self, forKey: .commands)
        )
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case commands
    }

    static func load(from url: URL) throws -> [TerminalLayout] {
        guard let yaml = try? String(contentsOf: url, encoding: .utf8) else {
            throw TerminalLayoutError.unreadable(url)
        }
        let layouts = try YAMLDecoder().decode([TerminalLayout].self, from: yaml)
        guard !layouts.isEmpty else { throw TerminalLayoutError.emptyFile }
        return layouts
    }
}

enum TerminalLayoutError: LocalizedError {
    case unreadable(URL)
    case emptyFile
    case emptyName
    case invalidCommandCount(name: String)
    case emptyCommand(name: String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let url):
            "“\(url.lastPathComponent)” could not be read as UTF-8 YAML."
        case .emptyFile:
            "The YAML file does not define any terminal layouts."
        case .emptyName:
            "Every terminal layout must have a non-empty name."
        case .invalidCommandCount(let name):
            "“\(name)” must define between 1 and \(TerminalSession.maximumPaneCount) commands."
        case .emptyCommand(let name):
            "“\(name)” contains an empty command."
        }
    }
}
