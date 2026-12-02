//
// PDF.swift
// ComicBook
//

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Adapter for PDF files: extract-only, rendering each page to a JPEG (`page_001.jpg`, 1-indexed).
///
/// PDFs never carry ComicInfo metadata, so `info` is always nil.
struct PDF: ComicBookAdapter {
  let path: String

  /// PDFs never carry ComicInfo.xml.
  func info() throws -> ComicBook.Info? { nil }

  func archive(options: ComicBook.ArchiveOptions) throws -> String {
    throw ComicBookError.notSupported("PDF archiving not supported")
  }

  /// Synthetic page list (`page_001.jpg` …) — one per PDF page, with no backing file until extracted.
  func pages() throws -> [ComicBook.Page] {
    guard let document = CGPDFDocument(URL(fileURLWithPath: path) as CFURL), document.numberOfPages > 0 else {
      return []
    }
    return (1...document.numberOfPages).map { pageNumber in
      let name = String(format: "page_%03d.jpg", pageNumber)
      return ComicBook.Page(path: name, name: name)
    }
  }

  /// Render each PDF page to a JPEG in the destination folder (default `<basename>.cb`).
  func extract(options: ComicBook.ExtractOptions) throws -> String {
    let destination = ComicBook.defaultOutputPath(forSource: path, newExtension: "cb", to: options.to)
    let destinationURL = URL(fileURLWithPath: destination)
    let dpi = CGFloat(options.dpi ?? 300)

    guard let document = CGPDFDocument(URL(fileURLWithPath: path) as CFURL) else {
      throw ComicBookError.extractionError("Could not open PDF '\(path)'")
    }

    do {
      try FileManager.default.createDirectory(at: destinationURL, withIntermediateDirectories: true)
    } catch {
      throw ComicBookError.extractionError(error.localizedDescription)
    }

    for pageNumber in 1...max(document.numberOfPages, 1) where pageNumber <= document.numberOfPages {
      guard let page = document.page(at: pageNumber) else { continue }
      let fileURL = destinationURL.appendingPathComponent(String(format: "page_%03d.jpg", pageNumber))
      try renderPage(page, to: fileURL, dpi: dpi)
    }

    if options.deleteOriginal { try? FileManager.default.removeItem(atPath: path) }
    return destination
  }

  /// One page rendered to a JPEG at the default 300 DPI, in memory.
  ///
  /// `path` is the page's synthetic name, `page_001.jpg` for the first page.
  func data(at path: String) throws -> Data {
    guard let document = CGPDFDocument(URL(fileURLWithPath: self.path) as CFURL) else {
      throw ComicBookError.extractionError("Could not open PDF '\(self.path)'")
    }
    let pageNumber = (1...max(document.numberOfPages, 1)).first {
      String(format: "page_%03d.jpg", $0) == path
    }
    guard let pageNumber, let page = document.page(at: pageNumber) else {
      throw ComicBookError.extractionError("No '\(path)' in '\(self.path)'")
    }

    let data = NSMutableData()
    guard
      let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
    else {
      throw ComicBookError.extractionError("Could not render '\(path)'")
    }
    try render(page, into: destination, dpi: 300, name: path)
    return data as Data
  }

  private func renderPage(_ page: CGPDFPage, to fileURL: URL, dpi: CGFloat) throws {
    guard
      let destination = CGImageDestinationCreateWithURL(
        fileURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else {
      throw ComicBookError.extractionError("Could not render page to '\(fileURL.lastPathComponent)'")
    }
    try render(page, into: destination, dpi: dpi, name: fileURL.lastPathComponent)
  }

  /// Draw `page` at `dpi` on white and finish `destination` with it as its only image.
  private func render(_ page: CGPDFPage, into destination: CGImageDestination, dpi: CGFloat, name: String) throws {
    let mediaBox = page.getBoxRect(.mediaBox)
    let scale = dpi / 72.0
    let width = max(Int((mediaBox.width * scale).rounded()), 1)
    let height = max(Int((mediaBox.height * scale).rounded()), 1)

    guard
      let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else {
      throw ComicBookError.extractionError("Could not create a rendering context")
    }

    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -mediaBox.origin.x, y: -mediaBox.origin.y)
    context.drawPDFPage(page)

    guard let image = context.makeImage() else {
      throw ComicBookError.extractionError("Could not render page to '\(name)'")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
      throw ComicBookError.extractionError("Could not write '\(name)'")
    }
  }
}
