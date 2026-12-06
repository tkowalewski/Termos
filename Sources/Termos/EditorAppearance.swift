import AppKit

/// Colors and typography shared by the custom editor.
enum EditorAppearance {
    static let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)

    static func theme(for appearance: NSAppearance) -> Theme {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
    }

    struct Theme {
        let text: NSColor
        let insertionPoint: NSColor
        let invisibles: NSColor
        let background: NSColor
        let lineHighlight: NSColor
        let selection: NSColor
        let keywords: NSColor
        let commands: NSColor
        let types: NSColor
        let attributes: NSColor
        let variables: NSColor
        let values: NSColor
        let numbers: NSColor
        let strings: NSColor
        let characters: NSColor
        let comments: NSColor
    }

    static let light = Theme(
        text: hex(0x1F1F24),
        insertionPoint: hex(0x000000),
        invisibles: hex(0xD6D6D6),
        background: hex(0xFFFFFF),
        lineHighlight: hex(0xECF5FF),
        selection: hex(0xB2D7FF),
        keywords: hex(0x9B2393),
        commands: hex(0x326D74),
        types: hex(0x0B4F79),
        attributes: hex(0x815F03),
        variables: hex(0x0F68A0),
        values: hex(0x6C36A9),
        numbers: hex(0x1C00CF),
        strings: hex(0xC41A16),
        characters: hex(0x1C00CF),
        comments: hex(0x5D6C79)
    )

    static let dark = Theme(
        text: hex(0xDFDFE0),
        insertionPoint: hex(0xFFFFFF),
        invisibles: hex(0x424D5B),
        background: hex(0x1F1F24),
        lineHighlight: hex(0x23252B),
        selection: hex(0x515B70),
        keywords: hex(0xFF7AB2),
        commands: hex(0x67B7A4),
        types: hex(0x6BDFFF),
        attributes: hex(0xCC9768),
        variables: hex(0x4EB0CC),
        values: hex(0xB281EB),
        numbers: hex(0xD9C97C),
        strings: hex(0xFF8170),
        characters: hex(0xD9C97C),
        comments: hex(0x7F8C98)
    )

    private static func hex(_ value: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }
}
