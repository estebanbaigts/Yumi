import Foundation

/// Where Yumi is kept: one JSON file on the device. No account, no server; nothing leaves the
/// iPhone. A file that cannot be read is set aside (never deleted) and a new Yumi starts.
struct CompanionStore: Sendable {
    let url: URL

    enum LoadError: Error, Equatable {
        /// Written by a newer version of the app.
        case newerVersion(Int)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    /// The saved Yumi, or nil when there is none yet.
    func load() throws -> Companion? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        struct Header: Decodable { var version: Int }
        if let header = try? Self.decoder.decode(Header.self, from: data), header.version > Companion.version {
            throw LoadError.newerVersion(header.version)
        }
        return try Self.decoder.decode(Companion.self, from: data)
    }

    func save(_ companion: Companion) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(companion).write(to: url, options: .atomic)
    }

    /// The saved Yumi, or a new one. An unreadable file is renamed with the date, kept for a fix.
    func loadOrStart(now: Date, catalog: Catalog) -> Companion {
        do {
            if let companion = try load() { return companion }
        } catch {
            // Broken, or written by a newer app: kept aside, so that saving the new Yumi never
            // overwrites it
            setAside(now: now)
        }
        return Companion(now: now, catalog: catalog)
    }

    private func setAside(now: Date) {
        let stamp = Int(now.timeIntervalSince1970)
        let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: aside)
    }
}
