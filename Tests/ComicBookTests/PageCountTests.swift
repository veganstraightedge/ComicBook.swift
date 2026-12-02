import Foundation
import Testing

@testable import ComicBook

struct PageCountTests {

  @Test(arguments: [
    "cbz/simple.cbz", "cb7/simple.cb7", "cbt/simple.cbt", "cbr/simple.cbr", "originals/simple", "pdf/simple.pdf",
  ])
  func testCountsThePages(fixture: String) throws {
    #expect(try ComicBook.load(try fixturePath(fixture)).pageCount() == 3)
  }

  @Test func testLeavesOutFilesThatAreNotPages() throws {
    #expect(try ComicBook.load(try fixturePath("cbz/front_cover.cbz")).pageCount() == 3)
  }
}
