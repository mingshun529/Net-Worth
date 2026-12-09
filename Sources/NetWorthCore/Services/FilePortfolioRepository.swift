import Foundation

/// Saves the app's data as a JSON file on this Mac.
public final class FilePortfolioRepository: PortfolioRepository {
    public enum LoadError: LocalizedError {
        /// The file couldn't be read. It was moved to `backupURL` so nothing is lost.
        case unreadableFile(backupURL: URL)
        /// The file was made by a newer version of the app.
        case newerVersion(Int)

        public var errorDescription: String? {
            switch self {
            case .unreadableFile(let backupURL):
                "Your data file couldn't be read. It was kept as \(backupURL.lastPathComponent) and the app started empty."
            case .newerVersion(let version):
                "Your data was saved by a newer version of the app (format \(version)). Update the app to open it."
            }
        }
    }

    public let fileURL: URL
    private let fileManager: FileManager

    public init(fileURL: URL, fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    /// The standard place for app data:
    /// ~/Library/Application Support/<folder>/<fileName>
    public static func applicationSupportFile(
        folder: String = "NetWorthTracker",
        fileName: String = "portfolio.json"
    ) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(fileName)
    }

    // MARK: PortfolioRepository

    public func load() throws -> SavedData {
        // First launch: no file yet, so start empty.
        guard fileManager.fileExists(atPath: fileURL.path) else { return SavedData() }

        let data = try Data(contentsOf: fileURL)

        // Refuse files from a newer app version rather than damaging them.
        let version = SavedDataMigrator.version(of: data, decoder: Self.decoder)
        if version > SavedData.currentVersion {
            throw LoadError.newerVersion(version)
        }

        do {
            let saved = try SavedDataMigrator.decode(data, decoder: Self.decoder)
            // Keep a copy of the old file before it's saved in the new format.
            if version < SavedData.currentVersion {
                keepCopy(of: data, version: version)
            }
            return saved
        } catch {
            // Move the bad file aside so the next save can't overwrite it.
            let backup = backupURL()
            try fileManager.moveItem(at: fileURL, to: backup)
            throw LoadError.unreadableFile(backupURL: backup)
        }
    }

    public func save(_ data: SavedData) throws {
        try fileManager.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let json = try Self.encoder.encode(data)
        // .atomic writes to a temporary file first, so a crash mid-save
        // can't leave a half-written file.
        try json.write(to: fileURL, options: .atomic)
    }

    // MARK: Helpers

    /// Saves "portfolio-v1-backup.json" next to the data file (once).
    private func keepCopy(of data: Data, version: Int) {
        let name = fileURL.deletingPathExtension().lastPathComponent
        let copyURL = fileURL.deletingLastPathComponent()
            .appendingPathComponent("\(name)-v\(version)-backup.json")
        guard !fileManager.fileExists(atPath: copyURL.path) else { return }
        try? data.write(to: copyURL, options: .atomic)
    }

    private func backupURL() -> URL {
        let stamp = Int(Date().timeIntervalSince1970)
        let name = fileURL.deletingPathExtension().lastPathComponent
        return fileURL.deletingLastPathComponent()
            .appendingPathComponent("\(name)-unreadable-\(stamp).json")
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        // Readable and stable, so the file is easy to inspect.
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
