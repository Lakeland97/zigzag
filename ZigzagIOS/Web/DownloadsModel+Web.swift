import Foundation

@MainActor
extension DownloadsModel {
    /// A download the engine can follow from the first byte to the finished file.
    struct PreparedDownload {
        let id: UUID
        let destination: URL
    }

    /// Creates the Downloads item and picks a unique place in the app's Downloads folder. The engine reports progress
    /// and completion back with `id`; the shell's model keeps its own list and share-sheet behaviour.
    func prepareDownload(response: URLResponse, suggestedFilename: String) -> PreparedDownload {
        let folder = Self.ensureFolder()
        let destination = Self.uniqueDestination(for: suggestedFilename, in: folder)
        let id = begin(filename: destination.lastPathComponent, sourceURL: response.url)
        return PreparedDownload(id: id, destination: destination)
    }
}
