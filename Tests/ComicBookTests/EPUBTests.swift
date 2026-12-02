import Foundation
import Testing

@testable import ComicBook

struct EPUBTests {

  func original(_ name: String) throws -> Data {
    try Data(contentsOf: URL(fileURLWithPath: try fixturePath("originals/simple/\(name)")))
  }

  @Test func testIsAnEPUB() throws {
    #expect(try ComicBook.load(try fixturePath("epub/fixed_layout.epub")).type == .epub)
  }

  @Test func testListsThePagesInReadingOrder() throws {
    let comic = try ComicBook.load(try fixturePath("epub/fixed_layout.epub"))
    #expect(try comic.pages().map(\.path) == ["OEBPS/images/c.jpg", "OEBPS/images/b.png", "OEBPS/images/a.gif"])
    #expect(try comic.pages().map(\.name) == ["c.jpg", "b.png", "a.gif"])
    #expect(try comic.pageCount() == 3)
  }

  @Test func testReadsOnePage() throws {
    let comic = try ComicBook.load(try fixturePath("epub/fixed_layout.epub"))
    #expect(try comic.pageData(try comic.pages()[1]) == (try original("page2.png")))
  }

  @Test func testListsItsFiles() throws {
    let comic = try ComicBook.load(try fixturePath("epub/fixed_layout.epub"))
    #expect(try comic.files(type: .images).map(\.name) == ["a.gif", "b.png", "c.jpg"])
  }

  @Test func testHasNoComicInfo() throws {
    #expect(try ComicBook.load(try fixturePath("epub/fixed_layout.epub")).info() == nil)
  }

  @Test func testListsTheManifestImagesWhenTheSpineShowsNone() throws {
    let comic = try ComicBook.load(try fixturePath("epub/manifest_only.epub"))
    #expect(try comic.pages().map(\.name) == ["b.png", "a.gif", "c.jpg"])
  }

  @Test func testTakesTheCoverFromThePackageDocument() throws {
    let comic = try ComicBook.load(try fixturePath("epub/manifest_only.epub"))
    #expect(try comic.coverPage()?.path == "OEBPS/images/c.jpg")
    #expect(try comic.coverData() == (try original("page1.jpg")))
  }

  @Test func testReadsAnEPUBNamedCBZAsAnEPUB() throws {
    let misnamed = tempPath(extension: "cbz")
    defer { try? FileManager.default.removeItem(atPath: misnamed) }
    try FileManager.default.copyItem(atPath: try fixturePath("epub/fixed_layout.epub"), toPath: misnamed)
    #expect(try ComicBook.load(misnamed).type == .epub)
  }

  @Test func testIsReadableButNotWritable() {
    #expect(ComicBook.ArchiveType.epub.isReadable)
    #expect(!ComicBook.ArchiveType.epub.isWritable)
    #expect(ComicBook.ArchiveType(fileExtension: "EPUB") == .epub)
  }
}
