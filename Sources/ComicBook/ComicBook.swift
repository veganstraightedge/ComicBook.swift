//
// ComicBook.swift
// ComicBook
//
// A Swift package for reading, extracting, archiving, and inspecting comic book archives
// (.cbz, .cbt, .cb7, .cbr, .cb folders, and PDF), with ComicInfo.xml metadata support.
//

import Foundation

/// A loaded comic book at a path, with a detected ``ArchiveType``.
public struct ComicBook {
  /// The absolute, normalized path to the comic book.
  public let path: String

  /// The detected type of the comic book.
  public let type: ArchiveType

  /// Load and validate a comic book at `path`.
  public init(path: String) throws {
    let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
    let tildeExpanded = (trimmed as NSString).expandingTildeInPath
    let absolute = URL(fileURLWithPath: tildeExpanded).standardizedFileURL.path
    self.path = absolute
    self.type = try ComicBook.determineType(absolute)
  }

  // MARK: - Convenience entry points

  /// Load a comic book at the given path, detecting its type.
  public static func load(_ path: String) throws -> ComicBook {
    try ComicBook(path: path)
  }

  /// Archive the folder/`.cb` at `path`. The output format is taken from `options.to`'s extension
  /// (defaults to `.cbz`). Returns the output path.
  @discardableResult
  public static func archive(_ path: String, options: ArchiveOptions = ArchiveOptions()) throws -> String {
    try ComicBook(path: path).archive(options: options)
  }

  /// Extract the archive at `path` into a folder.
  ///
  /// Returns the destination path.
  @discardableResult
  public static func extract(_ path: String, options: ExtractOptions = ExtractOptions()) throws -> String {
    try ComicBook(path: path).extract(options: options)
  }

  // MARK: - Instance API

  /// The image pages, in path order, as `Page` objects (no extraction).
  ///
  /// PDF renders synthetic pages, EPUB lists them in reading order, and CBA is a stub, so those
  /// stay custom.
  public func pages() throws -> [Page] {
    if type == .pdf || type == .epub || type == .cba { return try adapter().pages() }
    return try files(type: .images).map { Page(path: $0.path, name: $0.name) }
  }

  /// How many pages there are.
  ///
  /// Only the archive's list of members is read; nothing is extracted.
  public func pageCount() throws -> Int {
    try pages().count
  }

  /// The image data of one of this comic's pages.
  ///
  /// Only that page is read: the rest of the archive is not extracted. How much work that is
  /// depends on the format; see the README.
  public func pageData(_ page: Page) throws -> Data {
    try adapter().data(at: page.path)
  }

  /// Read the `ComicInfo.xml` metadata, or nil if there is none.
  public func info() throws -> Info? {
    if type == .folder { return try CB(path: path).info() }
    return try adapter().info()
  }

  /// The files in this comic, filtered by `type` (`.all` by default), in path order.
  public func files(type: Contents = .all) throws -> [Entry] {
    let entries = try adapter().entries()
    let filtered =
      switch type {
      case .all: entries
      case .images: entries.filter(\.isImage)
      case .imagesAndInfo: entries.filter { $0.isImage || $0.isInfo }
      }
    return filtered.sorted { $0.path < $1.path }
  }

  /// Extract this archive into a folder.
  ///
  /// Returns the destination path.
  @discardableResult
  public func extract(options: ExtractOptions = ExtractOptions()) throws -> String {
    switch type {
    case .folder: throw ComicBookError.notSupported("Cannot extract a folder")
    case .cb: throw ComicBookError.alreadyExtracted(path)
    default: return try adapter().extract(options: options)
    }
  }

  /// Archive this folder/`.cb` into an archive. Output format from `options.to`'s extension (default `.cbz`).
  @discardableResult
  public func archive(options: ArchiveOptions = ArchiveOptions()) throws -> String {
    guard type == .folder || type == .cb else {
      throw ComicBookError.notSupported("Cannot archive a \(type.rawValue) file")
    }

    let outputExtension =
      options.to.map { ($0 as NSString).pathExtension.lowercased() }.flatMap { $0.isEmpty ? nil : $0 } ?? "cbz"

    let archiver: ComicBookAdapter
    switch outputExtension {
    case "cb": archiver = CB(path: path)
    case "cb7": archiver = CB7(path: path)
    case "cbt": archiver = CBT(path: path)
    case "cbz": archiver = CBZ(path: path)
    case "cbr": throw ComicBookError.notSupported("Cannot archive to CBR format (RAR is proprietary)")
    case "cba": throw ComicBookError.notSupported("Cannot archive to CBA format (ACE is not supported)")
    default: throw ComicBookError.unsupportedFormat(".\(outputExtension)")
    }
    return try archiver.archive(options: options)
  }

  // MARK: - Internals

  func adapter() -> ComicBookAdapter {
    switch type {
    case .cbz: return CBZ(path: path)
    case .cb7: return CB7(path: path)
    case .cbt: return CBT(path: path)
    case .cbr: return CBR(path: path)
    case .cba: return CBA(path: path)
    case .epub: return EPUB(path: path)
    case .pdf: return PDF(path: path)
    case .cb, .folder: return CB(path: path)
    }
  }

  /// Detect the comic book type for a path that exists on disk.
  static func determineType(_ path: String) throws -> ArchiveType {
    let fileManager = FileManager.default
    var isDirectory: ObjCBool = false
    guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory) else {
      throw ComicBookError.pathDoesNotExist(path)
    }

    if isDirectory.boolValue {
      return (path as NSString).pathExtension.lowercased() == "cb" ? .cb : .folder
    }

    // The extension says whether this is a comic at all; a file with any other extension is refused,
    // whatever it contains.
    let named: ArchiveType
    switch (path as NSString).pathExtension.lowercased() {
    case "cbz": named = .cbz
    case "cb7": named = .cb7
    case "cbt": named = .cbt
    case "cbr": named = .cbr
    case "cba": named = .cba
    case "epub": named = .epub
    case "pdf": named = .pdf
    case let other: throw ComicBookError.unsupportedFileType(".\(other)")
    }

    // What the file contains says which format it is: comics are often mislabelled (a RAR named
    // `.cbz`). The extension decides only when the contents are not recognised.
    return ArchiveType.detecting(contentsOfFileAt: path) ?? named
  }

  // MARK: - Path helpers

  /// The default output path for an operation on `source`: `options.to` if set, otherwise the source's
  /// directory + basename (sans extension) + `.newExtension`.
  static func defaultOutputPath(forSource source: String, newExtension: String, to: String?) -> String {
    if let to { return to }
    let directory = (source as NSString).deletingLastPathComponent
    let base = ((source as NSString).lastPathComponent as NSString).deletingPathExtension
    return (directory as NSString).appendingPathComponent("\(base).\(newExtension)")
  }
}
