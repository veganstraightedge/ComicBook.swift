import Foundation
import Testing

@testable import ComicBook

struct CoverTests {

  @Test func testTheCoverIsTheFirstPage() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/simple.cbz"))
    #expect(try comic.coverPage()?.path == "simple/page1.jpg")
  }

  @Test func testTheCoverIsThePageComicInfoCallsTheFrontCover() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/front_cover.cbz"))
    #expect(try comic.coverPage()?.path == "page2.png")
  }

  @Test func testAComicWithNoPagesHasNoCover() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/empty.cbz"))
    #expect(try comic.coverPage() == nil)
    #expect(try comic.coverData() == nil)
  }

  @Test func testReadsTheCoverImage() throws {
    let comic = try ComicBook.load(try fixturePath("cbz/front_cover.cbz"))
    let original = try Data(contentsOf: URL(fileURLWithPath: try fixturePath("originals/simple/page2.png")))
    #expect(try comic.coverData() == original)
  }
}
