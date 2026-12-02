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

  func extract(options: ComicBook.ExtractOptions) throws -> String {
    throw ComicBookError.notImplemented("EPUB extraction not implemented yet")
  }
}
