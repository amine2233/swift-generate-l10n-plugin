import Foundation

/// The use case: read a catalog, render the accessors, write them only when they changed.
public struct L10nGenerator: Sendable {
    public enum Mode: Sendable {
        /// Write the file when its contents changed.
        case write
        /// Only compare; report `.outdated` instead of writing (for CI).
        case check
    }

    public enum Outcome: Sendable, Equatable {
        case unchanged
        case written
        case outdated
    }

    private let reader: any CatalogReading
    private let parser: any StringCatalogParsing
    private let renderer: any L10nCodeRendering
    private let store: any GeneratedCodeStoring
    private let diagnostics: any DiagnosticsReporting

    public init(
        reader: any CatalogReading,
        parser: any StringCatalogParsing,
        renderer: any L10nCodeRendering,
        store: any GeneratedCodeStoring,
        diagnostics: any DiagnosticsReporting
    ) {
        self.reader = reader
        self.parser = parser
        self.renderer = renderer
        self.store = store
        self.diagnostics = diagnostics
    }

    @discardableResult
    public func run(
        catalogPath: String,
        outputPath: String,
        options: GenerationOptions,
        mode: Mode = .write
    ) throws -> Outcome {
        let catalog = try parser.parse(reader.read(at: catalogPath))
        let rendered = renderer.render(catalog, options: options)
        rendered.warnings.forEach(diagnostics.warning)

        if store.existingContents(at: outputPath) == rendered.source {
            diagnostics.info("\(outputPath) is up to date (\(catalog.entries.count) keys)")
            return .unchanged
        }
        switch mode {
        case .check:
            diagnostics.warning("\(outputPath) is out of date with \(catalogPath)")
            return .outdated
        case .write:
            try store.write(rendered.source, to: outputPath)
            diagnostics.info("Generated \(outputPath) (\(catalog.entries.count) keys)")
            return .written
        }
    }
}
