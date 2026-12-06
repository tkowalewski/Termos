import Foundation
import Yams

struct TerminalLayout: Decodable {
    let name: String
    let dir: String?
    let commands: [String]

    init(name: String, dir: String? = nil, commands: [String]) throws {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw TerminalLayoutError.emptyName }
        guard !commands.isEmpty, commands.count <= TerminalSession.maximumPaneCount else {
            throw TerminalLayoutError.invalidCommandCount(name: trimmedName)
        }

        self.name = trimmedName
        let trimmedDirectory = dir?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedDirectory != "" else {
            throw TerminalLayoutError.emptyDirectory(name: trimmedName)
        }
        self.dir = trimmedDirectory
        self.commands = commands.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard self.commands.allSatisfy({ !$0.isEmpty }) else {
            throw TerminalLayoutError.emptyCommand(name: trimmedName)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            name: container.decode(String.self, forKey: .name),
            dir: container.decodeIfPresent(String.self, forKey: .dir),
            commands: container.decode([String].self, forKey: .commands)
        )
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case dir
        case commands
    }

    func directory(relativeTo baseDirectory: URL?) throws -> URL? {
        guard let dir else { return baseDirectory }

        let path = (dir as NSString).expandingTildeInPath
        let url = path.hasPrefix("/")
            ? URL(fileURLWithPath: path, isDirectory: true)
            : URL(fileURLWithPath: path, isDirectory: true, relativeTo: baseDirectory).standardizedFileURL
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw TerminalLayoutError.directoryNotFound(name: name, path: dir)
        }
        return url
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
    case emptyDirectory(name: String)
    case directoryNotFound(name: String, path: String)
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
        case .emptyDirectory(let name):
            "“\(name)” contains an empty directory."
        case .directoryNotFound(let name, let path):
            "The directory “\(path)” for “\(name)” does not exist or is not a directory."
        case .invalidCommandCount(let name):
            "“\(name)” must define between 1 and \(TerminalSession.maximumPaneCount) commands."
        case .emptyCommand(let name):
            "“\(name)” contains an empty command."
        }
    }
}
