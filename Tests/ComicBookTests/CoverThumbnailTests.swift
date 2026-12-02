import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import ComicBook

struct CoverThumbnailTests {

  /// The type and pixel size of an encoded image.
  func describe(_ data: Data) throws -> (type: String, width: Int, height: Int) {
    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    let type = try #require(CGImageSourceGetType(source)) as String
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    return (type, image.width, image.height)
  }

  @Test func testScalesTheCoverDownToTheLongestSide() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/front_cover.cbz"))
    let thumbnail = try describe(try #require(try comic.coverThumbnail(longestSide: 100)))
    #expect(thumbnail.type == UTType.jpeg.identifier)
    #expect(thumbnail.height == 100)
    #expect((64...65).contains(thumbnail.width))
  }

  @Test func testTheDefaultLongestSideIs600() throws {
    #expect(ComicBook.defaultThumbnailLongestSide == 600)
  }

  @Test func testIsAtMost600PixelsByDefault() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/front_cover.cbz"))
    #expect(try describe(try #require(try comic.coverThumbnail())).height == 600)
  }

  @Test func testDoesNotScaleASmallerCoverUp() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/front_cover.cbz"))
    #expect(try describe(try #require(try comic.coverThumbnail(longestSide: 1000))).height == 612)
  }

  @Test func testAComicWithNoPagesHasNoThumbnail() throws {
    #expect(try ComicBook.load(try fixturePath("cbz/empty.cbz")).coverThumbnail() == nil)
  }
}
