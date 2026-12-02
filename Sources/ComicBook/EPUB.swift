//
// EPUB.swift
// ComicBook
//

import Foundation

/// Adapter for EPUB files: read-only.
///
/// The pages are the images the package document lists, in reading order (see `EPUBPackage`). An
/// EPUB is a ZIP, so its members are read the way a CBZ's are.
struct EPUB: ComicBookAdapter {
  let path: String

  private var zip: CBZ { CBZ(path: path) }
  private var package: EPUBPackage { EPUBPackage(path: path) }

  /// Every file member of the EPUB, as Entries (paths are the in-archive entry names).
  func entries() throws -> [ComicBook.Entry] {
    try zip.entries()
  }

  /// The page images, in reading order.
  func pages() throws -> [ComicBook.Page] {
    try package.pagePaths().map { ComicBook.Page(path: $0, name: ($0 as NSString).lastPathComponent) }
  }

  /// The cover image the package document names, if any.
  func coverPath() throws -> String? {
    try package.coverPath()
  }

  /// The contents of the member at `path`, decompressing only that member.
  func data(at path: String) throws -> Data {
    try zip.data(at: path)
  }

  /// Read a `ComicInfo.xml` at the top of the EPUB, if there is one.
  func info() throws -> ComicBook.Info? {
    try zip.info()
  }

  func archive(options: ComicBook.ArchiveOptions) throws -> String {
    throw ComicBookError.notSupported("EPUB archiving not supported (extract it, then archive the folder)")
  }

  /// Write the pages into a folder (default `<basename>.cb`) as `page_001.jpg`, `page_002.png`, …
  /// in reading order, so the folder can be archived as a comic.
  ///
  /// Nothing else in the EPUB is written. Returns the destination path.
  func extract(options: ComicBook.ExtractOptions) throws -> String {
    let destination = ComicBook.defaultOutputPath(forSource: path, newExtension: "cb", to: options.to)
    let destinationURL = URL(fileURLWithPath: destination)
    let pagePaths = try package.pagePaths()
    // At least three digits, more when there are more pages, so the names sort in page order.
    let digits = max(3, String(pagePaths.count).count)

    do {
      try FileManager.default.createDirectory(at: destinationURL, withIntermediateDirectories: true)
      for (index, pagePath) in pagePaths.enumerated() {
        let number = String(index + 1)
        let padded = String(repeating: "0", count: digits - number.count) + number
        let name = "page_\(padded).\((pagePath as NSString).pathExtension)"
        try zip.data(at: pagePath).write(to: destinationURL.appendingPathComponent(name))
      }
    } catch let error as ComicBookError {
      throw error
    } catch {
      throw ComicBookError.extractionError(error.localizedDescription)
    }

    if options.deleteOriginal { try? FileManager.default.removeItem(atPath: path) }
    return destination
  }
}
