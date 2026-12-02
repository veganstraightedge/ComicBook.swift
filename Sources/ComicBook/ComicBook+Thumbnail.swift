//
// ComicBook+Thumbnail.swift
// ComicBook
//

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension ComicBook {
  /// How big `coverThumbnail` makes a cover unless told otherwise, in pixels on its longest side.
  public static let defaultThumbnailLongestSide = 600

  /// How good a thumbnail JPEG is, from 0 (smallest) to 1 (best).
  static let thumbnailQuality = 0.8

  /// The cover image (see ``coverPage()``) as a JPEG no bigger than `longestSide` pixels on its
  /// longest side, or nil for a comic with no pages.
  ///
  /// A cover already that small keeps its size; it is never scaled up. Only the cover page is read.
  ///
  /// - Throws: `ComicBookError.extractionError` when the cover is not an image ImageIO can read.
  public func coverThumbnail(longestSide: Int = ComicBook.defaultThumbnailLongestSide) throws -> Data? {
    guard let cover = try coverData() else { return nil }
    return try Self.jpegThumbnail(of: cover, longestSide: longestSide)
  }

  /// `imageData` re-encoded as a JPEG no bigger than `longestSide` pixels on its longest side.
  static func jpegThumbnail(of imageData: Data, longestSide: Int) throws -> Data {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: longestSide,
    ]
    guard
      let source = CGImageSourceCreateWithData(imageData as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else {
      throw ComicBookError.extractionError("Could not read the cover image")
    }

    let data = NSMutableData()
    guard
      let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
    else {
      throw ComicBookError.extractionError("Could not make a JPEG")
    }
    let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: thumbnailQuality]
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    guard CGImageDestinationFinalize(destination) else {
      throw ComicBookError.extractionError("Could not make a JPEG")
    }
    return data as Data
  }
}
