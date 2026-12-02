//
// EPUBPackage.swift
// ComicBook
//

import AEXML
import Foundation
import ZIPFoundation

/// An EPUB's package document (the OPF file that `META-INF/container.xml` points to): which of its
/// images are the pages, in reading order, and which is the cover.
///
/// Only the container, the package document and the spine's XHTML pages are read; no image is.
struct EPUBPackage {
  static let containerPath = "META-INF/container.xml"
  static let xhtmlMediaType = "application/xhtml+xml"

  /// The path to the EPUB file.
  let path: String

  /// The page images' paths in the EPUB, in reading order.
  ///
  /// These are the images the spine's pages show (an `<img>`, or an SVG `<image>`), or, when they
  /// show none, every image in the manifest, in manifest order. A cover that is not among them
  /// comes first.
  func pagePaths() throws -> [String] {
    let (archive, opf, manifest) = try load()

    var paths: [String] = []
    for item in spineItems(of: opf, manifest: manifest) {
      for image in imagesShown(by: item, in: archive) where !paths.contains(image) {
        paths.append(image)
      }
    }
    if paths.isEmpty {
      paths = manifest.map(\.path).filter(ComicBook.isImageFile)
    }

    guard let cover = cover(of: opf, manifest: manifest), !paths.contains(cover) else { return paths }
    return [cover] + paths
  }

  /// The cover image's path, or nil when the EPUB names none.
  ///
  /// That is the manifest item with the `cover-image` property (EPUB 3), or the one
  /// `<meta name="cover">` names (EPUB 2).
  func coverPath() throws -> String? {
    let (_, opf, manifest) = try load()
    return cover(of: opf, manifest: manifest)
  }

  /// `href`, a URL relative to the file at `from`, as a path in the EPUB.
  static func resolve(_ href: String, from: String) -> String {
    let withoutFragment = href.split(separator: "#", omittingEmptySubsequences: false).first.map(String.init) ?? ""
    let relative = withoutFragment.removingPercentEncoding ?? withoutFragment

    var components = from.split(separator: "/").dropLast().map(String.init)
    for component in relative.split(separator: "/").map(String.init) {
      switch component {
      case ".": continue
      case "..": _ = components.popLast()
      default: components.append(component)
      }
    }
    return components.joined(separator: "/")
  }

  // MARK: - Internals

  private func load() throws -> (archive: Archive, opf: AEXMLElement, manifest: [EPUBManifestItem]) {
    let archive: Archive
    do {
      archive = try Archive(url: URL(fileURLWithPath: path), accessMode: .read)
    } catch {
      throw ComicBookError.extractionError("Could not open '\(path)': \(error.localizedDescription)")
    }

    let container = try Self.xml(try read(Self.containerPath, from: archive))
    let rootfile = container.root.allDescendants { Self.localName($0.name) == "rootfile" }.first
    guard let opfPath = rootfile.flatMap({ Self.attribute("full-path", of: $0) }) else {
      throw ComicBookError.extractionError("No package document named in '\(path)'")
    }

    let opf = try Self.xml(try read(opfPath, from: archive)).root
    let manifest = Self.children(named: "manifest", of: opf).flatMap { Self.children(named: "item", of: $0) }
      .map { item in
        EPUBManifestItem(
          id: Self.attribute("id", of: item) ?? "",
          mediaType: Self.attribute("media-type", of: item) ?? "",
          path: Self.resolve(Self.attribute("href", of: item) ?? "", from: opfPath),
          properties: (Self.attribute("properties", of: item) ?? "").split(separator: " ").map(String.init))
      }
    return (archive, opf, manifest)
  }

  private func spineItems(of opf: AEXMLElement, manifest: [EPUBManifestItem]) -> [EPUBManifestItem] {
    let itemrefs = Self.children(named: "spine", of: opf).flatMap { Self.children(named: "itemref", of: $0) }
    return itemrefs.compactMap { itemref in
      let id = Self.attribute("idref", of: itemref)
      return manifest.first { $0.id == id }
    }
  }

  private func cover(of opf: AEXMLElement, manifest: [EPUBManifestItem]) -> String? {
    let metas = Self.children(named: "metadata", of: opf).flatMap { Self.children(named: "meta", of: $0) }
    let coverID = metas.first { Self.attribute("name", of: $0) == "cover" }.flatMap { Self.attribute("content", of: $0) }

    let item =
      manifest.first { $0.properties.contains("cover-image") }
      ?? manifest.first { $0.id == coverID }
    guard let item, ComicBook.isImageFile(item.path) else { return nil }
    return item.path
  }

  /// The images a spine item shows: itself if it is an image, or those its XHTML shows.
  ///
  /// An XHTML page that is not well-formed XML shows none.
  private func imagesShown(by item: EPUBManifestItem, in archive: Archive) -> [String] {
    if ComicBook.isImageFile(item.path) { return [item.path] }
    guard item.mediaType == Self.xhtmlMediaType,
      let page = try? Self.xml(try read(item.path, from: archive))
    else { return [] }

    let images = page.root.allDescendants { ["img", "image"].contains(Self.localName($0.name)) }
    return images.compactMap { image in
      let source = Self.localName(image.name) == "img" ? Self.attribute("src", of: image) : Self.attribute("href", of: image)
      return source.map { Self.resolve($0, from: item.path) }
    }
    .filter(ComicBook.isImageFile)
  }

  private func read(_ entryPath: String, from archive: Archive) throws -> Data {
    guard let entry = archive[entryPath], entry.type == .file else {
      throw ComicBookError.extractionError("No '\(entryPath)' in '\(path)'")
    }
    var data = Data()
    do {
      _ = try archive.extract(entry) { data.append($0) }
    } catch {
      throw ComicBookError.extractionError("Could not read '\(entryPath)' from '\(path)': \(error.localizedDescription)")
    }
    return data
  }

  private static func xml(_ data: Data) throws -> AEXMLDocument {
    do {
      return try AEXMLDocument(xml: data)
    } catch {
      throw ComicBookError.extractionError("Could not read XML: \(error.localizedDescription)")
    }
  }

  /// An element or attribute name without its namespace prefix (`opf:item` is `item`).
  private static func localName(_ name: String) -> String {
    name.split(separator: ":").last.map(String.init) ?? name
  }

  private static func children(named name: String, of element: AEXMLElement) -> [AEXMLElement] {
    element.children.filter { localName($0.name) == name }
  }

  private static func attribute(_ name: String, of element: AEXMLElement) -> String? {
    element.attributes.first { localName($0.key) == name }?.value
  }
}
