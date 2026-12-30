import Foundation
import L10nGeneratorCore

/// Infrastructure: the core ports implemented on the local file system and stderr.
struct FileCatalogReader: CatalogReading {
    struct NotFound: Error, CustomStringConvertible {
        let path: String
        var description: String { "String Catalog not found at \(path)" }
    }

    func read(at path: String) throws -> Data {
        guard let data = FileManager.default.contents(atPath: path) else { throw NotFound(path: path) }
        return data
    }
}

struct FileCodeStore: GeneratedCodeStoring {
    func existingContents(at path: String) -> String? {
        try? String(contentsOfFile: path, encoding: .utf8)
    }

    func write(_ contents: String, to path: String) throws {
        let directory = URL(fileURLWithPath: path).deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try contents.write(toFile: path, atomically: true, encoding: .utf8)
    }
}

struct StandardErrorDiagnostics: DiagnosticsReporting {
    func info(_ message: String) {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
    }

    func warning(_ message: String) {
        // `warning:` is picked up by Xcode and SwiftPM as a diagnostic.
        FileHandle.standardError.write(Data("warning: \(message)\n".utf8))
    }
}
