import Foundation
import Testing

@testable import ComicBook

struct EPUBPackageTests {

  @Test func testListsTheImagesTheSpinePagesShowInReadingOrder() throws {
    let package = EPUBPackage(path: try fixturePath("epub/fixed_layout.epub"))
    #expect(try package.pagePaths() == ["OEBPS/images/c.jpg", "OEBPS/images/b.png", "OEBPS/images/a.gif"])
  }

  @Test func testFindsTheCoverImage() throws {
    let package = EPUBPackage(path: try fixturePath("epub/fixed_layout.epub"))
    #expect(try package.coverPath() == "OEBPS/images/c.jpg")
  }

  @Test func testListsTheManifestImagesWhenTheSpineShowsNone() throws {
    let package = EPUBPackage(path: try fixturePath("epub/manifest_only.epub"))
    #expect(try package.pagePaths() == ["OEBPS/images/b.png", "OEBPS/images/a.gif", "OEBPS/images/c.jpg"])
  }

  @Test func testFindsTheCoverNamedByMetaCover() throws {
    let package = EPUBPackage(path: try fixturePath("epub/manifest_only.epub"))
    #expect(try package.coverPath() == "OEBPS/images/c.jpg")
  }

  @Test(arguments: [
    ("images/a.gif", "OEBPS/content.opf", "OEBPS/images/a.gif"),
    ("../images/a.gif", "OEBPS/pages/page-1.xhtml", "OEBPS/images/a.gif"),
    ("./a%20b.png#frag", "content.opf", "a b.png"),
  ])
  func testResolvesAnHrefFromTheFileItIsIn(href: String, from: String, expected: String) {
    #expect(EPUBPackage.resolve(href, from: from) == expected)
  }
}
