import Foundation

/// Web pages from a search, and the tables on them.
public enum WebNotes {
    public struct Page: Sendable {
        public var title: String
        public var markdown: String

        public init(title: String, markdown: String) {
            self.title = title
            self.markdown = markdown
        }
    }

    /// Splits a list of results where each one starts with a "Title:" line.
    public static func pages(fromList text: String) -> [Page] {
        "\n\(text)".components(separatedBy: "\nTitle: ").dropFirst().map { part in
            let lines = part.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
            return Page(title: String(lines[0]), markdown: lines.count > 1 ? String(lines[1]) : "")
        }
    }

    /// Many tables have a column for Windows and one for the Mac. Only the Mac's is kept.
    static func macColumns(_ markdown: String) -> String {
        var dropped: Set<Int> = []
        return markdown.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            guard line.contains("|") else { dropped = []; return String(line) }
            let cells = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            func columns(_ names: Set<String>) -> Set<Int> {
                Set(cells.indices.filter { index in
                    cells[index].count < 30 && cells[index].lowercased().split { !$0.isLetter }.contains { names.contains(String($0)) }
                })
            }
            let mac = columns(["mac", "macos"]), others = columns(["windows", "win", "linux", "pc"])
            if !mac.isEmpty, !others.isEmpty { dropped = others.subtracting(mac) }
            return cells.enumerated().filter { !dropped.contains($0.offset) }.map(\.element).joined(separator: "|")
        }.joined(separator: "\n")
    }
}
