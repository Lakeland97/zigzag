import SwiftUI
import UniformTypeIdentifiers

/// The exported bookmarks file, handed to `fileExporter` so the save panel writes it to Files or iCloud Drive.
struct BookmarksHTMLDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.html] }

    var html: String

    init(html: String) {
        self.html = html
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        html = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(html.utf8))
    }
}
