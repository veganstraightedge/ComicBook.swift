//
// ComicBook+Cover.swift
// ComicBook
//

import ComicInfo
import Foundation

extension ComicBook {
  /// The cover page, or nil for a comic with no pages.
  ///
  /// That is the page the comic's `ComicInfo.xml` marks `FrontCover`, if it marks one that is
  /// there, then the cover the format itself names (an EPUB's cover image), and otherwise the
  /// first page. Only the archive's list of members and its `ComicInfo.xml` are read. A
  /// `ComicInfo.xml` that can't be read is passed over.
  public func coverPage() throws -> Page? {
    let pages = try pages()
    let frontCover = (try? info())??.pages.first { $0.types.contains(.frontCover) }
    if let frontCover, pages.indices.contains(frontCover.image) {
      return pages[frontCover.image]
    }
    if let namedCover = try adapter().coverPath(), let page = pages.first(where: { $0.path == namedCover }) {
      return page
    }
    return pages.first
  }

  /// The image data of the cover page (see ``coverPage()``), or nil for a comic with no pages.
  ///
  /// Only that page is read; the rest of the comic is not extracted.
  public func coverData() throws -> Data? {
    guard let page = try coverPage() else { return nil }
    return try pageData(page)
  }
}
