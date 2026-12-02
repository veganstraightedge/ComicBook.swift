import Foundation
import Testing

@testable import ComicBook

struct PageDataTests {

  func originalPage1() throws -> Data {
    try Data(contentsOf: URL(fileURLWithPath: try fixturePath("originals/simple/page1.jpg")))
  }

  @Test(arguments: ["cbz/simple.cbz", "cb7/simple.cb7", "cbt/simple.cbt", "cbr/simple.cbr", "originals/simple"])
  func testReadsOnePageWithoutExtracting(fixture: String) throws {
    let comic = try ComicBook.load(try fixturePath(fixture))
    let page = try #require(try comic.pages().first)
    #expect(page.name == "page1.jpg")
    #expect(try comic.pageData(page) == (try originalPage1()))
  }

  @Test func testRendersOnePageOfAPDFToAJPEG() throws {
    let comic = try ComicBook.load(try fixturePath("pdf/simple.pdf"))
    let page = try #require(try comic.pages().last)
    let data = try comic.pageData(page)
    #expect(data.starts(with: [0xFF, 0xD8, 0xFF]))
  }

  @Test func testThrowsForAPDFPageThatIsNotThere() throws {
    let comic = try ComicBook.load(try fixturePath("pdf/simple.pdf"))
    #expect(throws: ComicBookError.self) {
      try comic.pageData(ComicBook.Page(path: "page_004.jpg", name: "page_004.jpg"))
    }
  }

  @Test func testThrowsForAPageThatIsNotThere() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/simple.cbz"))
    #expect(throws: ComicBookError.self) {
      try comic.pageData(ComicBook.Page(path: "missing.jpg", name: "missing.jpg"))
    }
  }
}
