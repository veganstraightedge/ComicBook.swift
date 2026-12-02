//
// EPUBManifestItem.swift
// ComicBook
//

/// One file an EPUB's manifest lists.
struct EPUBManifestItem: Equatable {
  /// The item's id, which the spine and `<meta name="cover">` refer to.
  let id: String
  /// The item's media type, such as `application/xhtml+xml` or `image/jpeg`.
  let mediaType: String
  /// Where the file is in the EPUB (resolved from the item's `href`).
  let path: String
  /// The item's `properties`, such as `cover-image`.
  let properties: [String]
}
