import Foundation

// The ports of the generator. The core only depends on these protocols; the CLI composition root
// injects the file system implementations, tests inject in-memory fakes.

/// Turns raw String Catalog bytes into the domain model.
public protocol StringCatalogParsing: Sendable {
    func parse(_ data: Data) throws -> StringCatalog
}

/// Renders the Swift source for a catalog.
public protocol L10nCodeRendering: Sendable {
    func render(_ catalog: StringCatalog, options: GenerationOptions) -> RenderedCode
}

/// Reads the catalog bytes from wherever they live.
public protocol CatalogReading: Sendable {
    func read(at path: String) throws -> Data
}

/// Persists the generated source.
public protocol GeneratedCodeStoring: Sendable {
    /// The current contents at `path`, or `nil` when nothing exists yet.
    func existingContents(at path: String) -> String?
    func write(_ contents: String, to path: String) throws
}

/// Receives the warnings and progress messages of a run.
public protocol DiagnosticsReporting: Sendable {
    func info(_ message: String)
    func warning(_ message: String)
}

/// The Swift source produced for a catalog, plus the problems found while rendering it.
public struct RenderedCode: Sendable, Equatable {
    public var source: String
    public var warnings: [String]

    public init(source: String, warnings: [String] = []) {
        self.source = source
        self.warnings = warnings
    }
}
