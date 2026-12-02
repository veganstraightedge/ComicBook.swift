# Agent

Dev-process and architecture notes for ComicBook.swift. Mirrors ComicInfo.swift's conventions.

## Project overview

- **Source**: the Ruby gem `comicbook` (at `../comicbook`). Swift target: this package.
- **Sibling**: ComicInfo.swift (`../ComicInfo.swift`), depended on for `ComicInfo.xml` parsing.
- TDD: small failing test → make pass → commit, staying green.

## Development

- Swift 6.4+, Swift Testing (not XCTest), `swift format` (2-space, `.swift-format`).
- `script/{build,test,lint,format,run}`; `script/lint` is `swift format lint --strict` (warnings fail).
- One type per file; file header `//\n// File.swift\n// ComicBook\n//`.

## Architecture (CRITICAL — same pattern as ComicInfo.swift)

- `public struct ComicBook` is **both the loaded comic and the namespace**: a value with `path` +
  detected `ArchiveType` (mirroring the gem's `ComicBook` class — `ComicBook(path:).pages()`), while
  also nesting all domain types, spread across files via `extension ComicBook { ... }` (Swift can't
  declare nested types in extensions of _other_ files, so each file reopens it).
- The one top-level type is `ComicBookError` (in `Errors.swift`), like `ComicInfoError`.
- `ComicBook.Info` is a `typealias` for `ComicInfo.Issue` (the gem's `ComicBook::Info = ComicInfo::Issue`).
- Per-format adapters conform to the internal `ComicBookAdapter` protocol (`pages`/`info`/`archive`/
  `extract`). One file per format: `CB`, `CBZ`, `CBT`, `CB7`, `CBR`, `CBA`, `EPUB`, `PDF`.
- Every adapter reads one member with `data(at:)` (behind `pageData`, `coverData`, `coverThumbnail`),
  so a cover or page never needs the whole archive extracted.

## Format strategy

| Format      | Library                                         | Notes                                  |
| ----------- | ----------------------------------------------- | -------------------------------------- |
| CBZ         | ZIPFoundation                                   | read + write                           |
| CBT         | PLzmaSDK (our fork; see `doc/plzmasdk-fork.md`) | read + write, in-process, uncompressed |
| CB7         | PLzmaSDK (our fork; see `doc/plzmasdk-fork.md`) | read + write, in-process               |
| CBR         | Unrar.swift (RARLAB unrar)                      | read-only, in-process                  |
| EPUB        | ZIPFoundation + AEXML (`EPUBPackage`)           | read-only; pages in OPF reading order  |
| PDF         | CoreGraphics / ImageIO                          | extract-only, native                   |
| CB / folder | FileManager                                     | uncompressed                           |
| CBA         | —                                               | ACE; unimplemented stubs (matches gem) |

## Key behaviors (match the gem)

- Archiving includes **all files by default** (`ArchiveOptions.contents`: `.all` / `.images` / `.imagesAndInfo`); extraction is lossless unless `ExtractOptions.imagesOnly`.
- Default extract dir = `<basename>.cb`; default archive ext = `.cbz`.
- Page `path`: archive → entry name; `.cb` or plain folder → relative to the folder. Pages are ordered by full path.
- Archive type detection is content-based: the file's leading bytes decide the format, so a RAR
  named `.cbz` is read as a `.cbr`. The extension only gates which files count as comics, and breaks
  the tie when the bytes are not recognised. (The gem goes by extension alone.)
- Image detection is extension-based, case-insensitive: `.jpg .jpeg .png .gif .bmp .webp`.

## Status

All formats are implemented (CBA/ACE intentionally unsupported, matching the gem). See `CHANGELOG.md`.

The library builds for macOS and iOS; CI builds both. Tests run on macOS only.
