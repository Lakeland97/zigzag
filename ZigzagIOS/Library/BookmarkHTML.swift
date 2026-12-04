import Foundation

/// One page read from a browser's bookmarks file, with the folder path it lived in.
struct ParsedBookmark: Equatable {
    var title: String
    var url: URL
    /// Nested browser folders joined with " / "; nil at the top level or inside a browser root folder.
    var folder: String? = nil
}

/// A whole Netscape bookmarks file: pages plus the folders they were in, including empty ones.
struct ParsedBookmarkFile: Equatable {
    var bookmarks: [ParsedBookmark] = []
    var folders: [String] = []
}

/// The Netscape bookmarks HTML that Firefox, Safari, Chrome and Edge export: `<H3>` folders over `<DL>` lists,
/// `<A HREF>` pages. A tolerant scanner, since the files are rarely well formed.
///
/// The Mac app's `Zigzag/Import/BookmarksHTML.swift` has the same idea, but it returns `ImportBatch` and
/// `ImportProblem` from `Zigzag/Import/ImportBatch.swift`, which imports AppKit and SQLite3 for the browser importers.
/// It therefore does not compile into the iOS target, and this small Foundation-only reader/writer lives here instead.
enum BookmarkHTML {
    /// UTF-8, else Latin-1 for old exports.
    static func parse(_ data: Data) -> ParsedBookmarkFile {
        let text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? ""
        return parse(text)
    }

    static func parse(_ html: String) -> ParsedBookmarkFile {
        struct Frame { let name: String?; let skipped: Bool }
        enum Pending { case none, folder(String?), skipped }

        var stack: [Frame] = []
        var pending = Pending.none
        var file = ParsedBookmarkFile()
        var seenFolders: Set<String> = []
        let chars = Array(html.utf16)
        var i = 0

        /// The text from `start` up to the next tag, decoded and trimmed.
        func textRun(from start: Int) -> String {
            var end = start
            while end < chars.count, chars[end] != 0x3C { end += 1 }  // "<"
            let raw = String(decoding: chars[start..<end], as: UTF16.self)
            return decodeEntities(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        while i < chars.count {
            guard chars[i] == 0x3C else { i += 1; continue }  // "<"
            // The tag runs to the first ">" outside quotes.
            var j = i + 1
            var quote: UInt16 = 0
            while j < chars.count {
                let character = chars[j]
                if quote != 0 {
                    if character == quote { quote = 0 }
                } else if character == 0x22 || character == 0x27 {
                    quote = character
                } else if character == 0x3E {
                    break
                }
                j += 1
            }
            guard j < chars.count else { break }
            let tag = String(decoding: chars[(i + 1)..<j], as: UTF16.self)
            i = j + 1
            let closing = tag.hasPrefix("/")
            let body = closing ? tag.dropFirst() : tag[...]
            let name = body.prefix { $0.isLetter || $0.isNumber }.uppercased()
            let skipping = stack.last?.skipped ?? false

            switch (name, closing) {
            case ("DL", false):
                switch pending {
                case .folder(let folder): stack.append(Frame(name: folder, skipped: skipping))
                case .skipped: stack.append(Frame(name: nil, skipped: true))
                case .none: stack.append(Frame(name: nil, skipped: skipping))
                }
                pending = .none

            case ("DL", true):
                if !stack.isEmpty { stack.removeLast() }
                pending = .none

            case ("H3", false):
                guard !skipping else {
                    pending = .skipped
                    continue
                }
                let attributes = attributes(of: body.dropFirst(name.count))
                let title = textRun(from: i)
                let top = !stack.contains { $0.name != nil }
                if isReadingList(title, attributes, top: top) {
                    pending = .skipped
                } else if isBrowserRoot(title, attributes, top: top) {
                    // The browser's own Bookmarks Bar / Menu: its pages belong at the top level, not in a
                    // folder named after it.
                    pending = .folder(nil)
                } else {
                    let leaf = title.isEmpty
                        ? String(localized: "Folder", comment: "Name of an imported folder that had none.")
                        : title
                    let path = (stack.compactMap(\.name) + [leaf]).joined(separator: " / ")
                    if seenFolders.insert(path.lowercased()).inserted { file.folders.append(path) }
                    pending = .folder(leaf)
                }

            case ("A", false):
                pending = .none
                guard !skipping else { continue }
                let attributes = attributes(of: body.dropFirst(name.count))
                // Old Firefox live bookmarks (feeds), and anything that isn't a web page.
                guard attributes["FEEDURL"] == nil,
                      let href = attributes["HREF"],
                      let url = URL(string: href.trimmingCharacters(in: .whitespacesAndNewlines)),
                      let scheme = url.scheme?.lowercased(),
                      scheme == "http" || scheme == "https" else { continue }
                let title = textRun(from: i)
                let path = stack.compactMap(\.name).joined(separator: " / ")
                file.bookmarks.append(ParsedBookmark(title: title, url: url, folder: path.isEmpty ? nil : path))

            default:
                break
            }
        }
        return file
    }

    /// This library as a file every browser can import. Unfiled pages come first, then one folder per bookmark
    /// folder. A bookmark whose folder has vanished is written at the top level rather than being lost.
    static func export(folders: [BookmarkFolder], bookmarks: [Bookmark]) -> String {
        var out = """
        <!DOCTYPE NETSCAPE-Bookmark-file-1>
        <!-- This is an automatically generated file.
             It will be read and overwritten.
             DO NOT EDIT! -->
        <META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">
        <TITLE>Bookmarks</TITLE>
        <H1>Bookmarks</H1>
        <DL><p>

        """

        func writePage(_ bookmark: Bookmark, indent: String) {
            let title = bookmark.title.isEmpty ? bookmark.url.absoluteString : bookmark.title
            out += "\(indent)<DT><A HREF=\"\(escape(bookmark.url.absoluteString, quotes: true))\">\(escape(title))</A>\n"
        }

        for bookmark in bookmarks where bookmark.folderID == nil {
            writePage(bookmark, indent: "    ")
        }

        let known = Set(folders.map(\.id))
        for folder in folders {
            out += "    <DT><H3>\(escape(folder.name))</H3>\n    <DL><p>\n"
            for bookmark in bookmarks where bookmark.folderID == folder.id {
                writePage(bookmark, indent: "        ")
            }
            out += "    </DL><p>\n"
        }

        for bookmark in bookmarks {
            guard let folderID = bookmark.folderID, !known.contains(folderID) else { continue }
            writePage(bookmark, indent: "    ")
        }

        return out + "</DL><p>\n"
    }

    /// Toolbar and Other Bookmarks by attribute; Safari's roots by name.
    private static func isBrowserRoot(_ title: String, _ attributes: [String: String], top: Bool) -> Bool {
        if attributes["PERSONAL_TOOLBAR_FOLDER"] != nil || attributes["UNFILED_BOOKMARKS_FOLDER"] != nil { return true }
        if let id = attributes["ID"], ["BookmarksBar", "BookmarksMenu"].contains(id) { return true }
        guard top else { return false }
        let roots: Set<String> = ["favorites", "favourites", "bookmarks bar", "bookmarks menu", "bookmarks toolbar",
                                  "other bookmarks", "个人收藏", "书签栏", "书签菜单", "书签工具栏", "其他书签"]
        return roots.contains(title.lowercased())
    }

    /// Safari's Reading List, skipped as in the Safari importer.
    private static func isReadingList(_ title: String, _ attributes: [String: String], top: Bool) -> Bool {
        if attributes["ID"] == "com.apple.ReadingList" { return true }
        return top && ["reading list", "阅读列表"].contains(title.lowercased())
    }

    /// Attributes by upper-case name, values decoded.
    private static func attributes(of text: Substring) -> [String: String] {
        var result: [String: String] = [:]
        var rest = text
        while true {
            rest = rest.drop { $0.isWhitespace || $0 == "/" }
            let key = rest.prefix { !$0.isWhitespace && $0 != "=" && $0 != ">" }
            guard !key.isEmpty else { break }
            rest = rest.dropFirst(key.count).drop(while: \.isWhitespace)
            var value = ""
            if rest.first == "=" {
                rest = rest.dropFirst().drop(while: \.isWhitespace)
                if let quote = rest.first, quote == "\"" || quote == "'" {
                    let inner = rest.dropFirst()
                    let end = inner.firstIndex(of: quote) ?? inner.endIndex
                    value = String(inner[..<end])
                    rest = end < inner.endIndex ? inner[inner.index(after: end)...] : inner[end...]
                } else {
                    let bare = rest.prefix { !$0.isWhitespace }
                    value = String(bare)
                    rest = rest.dropFirst(bare.count)
                }
            }
            result[key.uppercased()] = decodeEntities(value)
        }
        return result
    }

    /// "Tom &amp; Jerry&#39;s" → "Tom & Jerry's": the named entities exports use, and numbered ones.
    private static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        let named = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}"]
        var result = ""
        var rest = text[...]
        while let amp = rest.firstIndex(of: "&") {
            result += rest[..<amp]
            let after = rest[rest.index(after: amp)...]
            if let semi = after.prefix(10).firstIndex(of: ";") {
                let name = after[..<semi]
                var decoded: String?
                if name.hasPrefix("#x") || name.hasPrefix("#X") {
                    decoded = UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
                } else if name.hasPrefix("#") {
                    decoded = UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
                } else {
                    decoded = named[String(name).lowercased()]
                }
                if let decoded {
                    result += decoded
                    rest = after[after.index(after: semi)...]
                    continue
                }
            }
            result += "&"
            rest = after
        }
        return result + rest
    }

    /// Text for HTML: `&`, `<` and `>`, and in an attribute `"` too.
    private static func escape(_ text: String, quotes: Bool = false) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += quotes ? "&quot;" : "\""
            default: result.append(character)
            }
        }
        return result
    }
}
