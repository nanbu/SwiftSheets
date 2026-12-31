# Changelog

Notable changes per release. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versions follow [SemVer](https://semver.org/). The pre-1.0 releases used minor versions for API changes; from 1.0,
the [API stability policy](docs/api-stability.md) applies.

`SwiftSheetsInfo.version` is bumped in the release commit itself and is what the library stamps into the files it
writes, so the constant, the README's status line and the tag always name the same version.

## [Unreleased]

### Changed

- The internal zlib module map is named `CSheetZlib` instead of `CZlib`, so the package no longer collides with another
  package that declares a target called `CZlib`. The public API is unchanged.

### Fixed

- An XLSX `<col>` whose `max` is below its `min`, or whose `min` is not a column, no longer crashes the reader; it is
  ignored. ODS repeat counts near the largest integer no longer overflow.

## [2.1.1] — 2026-10-23

A patch release; the public API is unchanged from 2.1.0. See [the validation record](docs/release-2.1.1.md).

### Fixed

- XLSX shared-formula followers now move every relative reference by their offset from the master, not only
  unqualified cells: whole rows and columns (`SUM(D:D)` → `SUM(E:E)`, as Excel shows) and sheet-qualified cells
  (`Data!A1` → `Data!A2`). A reference moved off the sheet becomes `#REF!`. Because followers are written back as
  ordinary formulas, this also corrects files rewritten from such workbooks.

## [2.1.0] — 2026-10-17

Additive drawing, dynamic-array and diagnostic APIs; existing 2.0 source remains compatible.
Native Excel validation used the maintainer-authorized read-only scope. Repair-free opening and selected
rendering were observed; modern-function/spill recalculation and Excel edit/refresh/save round trips remain
unverified. See [the validation record](docs/release-2.1.0.md). The library records formulas and cached values;
it does not calculate spills.

### Added

- XLSX drawing inspection through `Sheet.drawingInfo`: ordered groups, local transforms, paragraphs and runs,
  body properties, theme typefaces, and selected source geometry/effect properties. This immutable source snapshot
  supplements the editable shape/image/chart lists; it does not perform rendering or update after edits.
- Exact EMU `drawingAnchor` information on read shapes, images and charts, retained when XLSX drawings are rebuilt.
  Assigning the existing anchor clears its source precision so an explicit move takes effect.
- `Table.dynamicArrayOrigins` distinguishes spill origins from legacy entries in `arrayFormulas`. XLSX resolves
  XLDAPR through the metadata relationship, retains unknown metadata and cell/value indices, and writes canonical
  dynamic-array metadata for new workbooks. Changes requiring an unsafe rewrite of unknown records are refused.
- `ConversionWarning.context` optionally identifies a stable cause code, package part, object and source
  preservation outcome independently of the message. Existing initializers and messages remain usable.
- A deterministic synthetic consumer specimen and an independent openpyxl/package verification script under
  `Tests/ConsumerInterop`; rendering and native Excel recalculation are separate acceptance checks.

### Fixed

- Parse Excel spill references such as `A1#` and `'Other Sheet'!B2#` as the existing
  `_xlfn.ANCHORARRAY` call AST, so sheet renames and structural edits follow the origin without a new public enum
  case. Known FILTER/SORT and related function input names are written with their required OOXML namespaces;
  quoted strings and unknown namespaces are retained. Numbers retains its existing known-function registry lookup.
- Clear former dynamic-array result values when a spill range shrinks or is removed, and move array ranges,
  origins and source metadata indices with structural edits.
- Report source drawing properties that are simplified on rebuilding or conversion, including rotation and
  per-run formatting, rather than silently presenting those properties as preserved.

- Emit newly authored XLDAPR metadata with the lowercase extension URI that Excel for Mac opens without repair.
  Existing uppercase and mixed-case metadata remains readable and is preserved byte-for-byte.

## [2.1.0-rc.1] — 2026-10-15

Release candidate for additive APIs; existing 2.0 source remains compatible. Native Excel rendering and
dynamic-array recalculation, plus the remaining manual checklist in MAINTENANCE.md, are pending.
This candidate is not the completed stable release.

### Added

- XLSX drawing inspection through `Sheet.drawingInfo`: ordered groups, local transforms, paragraphs and runs,
  body properties, theme typefaces, and selected source geometry/effect properties. This immutable source snapshot
  supplements the editable shape/image/chart lists; it does not perform rendering or update after edits.
- Exact EMU `drawingAnchor` information on read shapes, images and charts, retained when XLSX drawings are rebuilt.
  Assigning the existing anchor clears its source precision so an explicit move takes effect.
- `Table.dynamicArrayOrigins` distinguishes spill origins from legacy entries in `arrayFormulas`. XLSX resolves
  XLDAPR through the metadata relationship, retains unknown metadata and cell/value indices, and writes canonical
  dynamic-array metadata for new workbooks. Changes requiring an unsafe rewrite of unknown records are refused.
- `ConversionWarning.context` optionally identifies a stable cause code, package part, object and source
  preservation outcome independently of the message. Existing initializers and messages remain usable.
- A deterministic synthetic consumer specimen and an independent openpyxl/package verification script under
  `Tests/ConsumerInterop`; rendering and native Excel recalculation are separate acceptance checks.

### Fixed

- Parse Excel spill references such as `A1#` and `'Other Sheet'!B2#` as the existing
  `_xlfn.ANCHORARRAY` call AST, so sheet renames and structural edits follow the origin without a new public enum
  case. Known FILTER/SORT and related function input names are written with their required OOXML namespaces;
  quoted strings and unknown namespaces are retained. Numbers retains its existing known-function registry lookup.
- Clear former dynamic-array result values when a spill range shrinks or is removed, and move array ranges,
  origins and source metadata indices with structural edits.
- Report source drawing properties that are simplified on rebuilding or conversion, including rotation and
  per-run formatting, rather than silently presenting those properties as preserved.

## [2.0.0] — 2026-10-09

Async versions of the calls that open, inspect, save and convert a workbook, and the default of the `format:` argument
1.2.0 added (spec Appendix B.108), both announced in 1.2.0. Synchronous code compiles and behaves as in 1.x, but async
code needs `await` on those calls — a source break, and the reason this is a major release.
[Migrating to 2.0](docs/migrating-to-2.0.md) shows the change.

### Changed

- **In async code, `read`, `inspect`, `write` and `convert` are async and need `await`.** `Workbook` and every
  `CodecSet` have async versions under the same names, as do the password forms of SheetDecrypt and SheetEncrypt,
  `decrypt` and `encrypt`. Swift picks them inside an async function, so an existing call there stops compiling until
  `await` is added; the compiler offers the fix. They run the same synchronous engine on the calling task, away from
  its actor (`@concurrent`; no detached task), and are neither faster nor smaller in memory. The initializers and the
  row-by-row reader and writer are unchanged.

### Removed

- **`read(contentsOf:options:)` → `read(contentsOf:format:options:)`.** `format:` defaults to nil, and the functions
  without it — `read`, `inspect` and `Workbook(contentsOf:)`, on `Workbook`, on `CodecSet` and with a password — are
  gone, as 1.2.0 announced. Every call compiles unchanged; only a reference to one of them as a value by its old full
  name needs the new one.

### Added

- **Cancelling an async call stops it.** It throws `CancellationError` before it starts, between the parts of a
  package, at the first tag past each 64 KiB of XML, after a read, and immediately before a file is replaced, so a
  cancelled save leaves whatever was at the destination untouched. A save that got past that point has been made and
  says so. A step with no check inside it — a password's key derivation, a CSV parse — finishes first, so this is not
  a deadline. Synchronous calls never stop for cancellation, even on a cancelled task: a save made while a task winds
  down still saves.

## [1.2.0] — 2026-10-09

A file can be read as a named format, as bytes can, and 2.0.0 is announced (spec Appendix B.107).

### Added

- **A file takes `format:` as bytes do.** `read(contentsOf:format:options:)`, `inspect(contentsOf:format:options:)`
  and `Workbook(contentsOf:format:options:)` — on `Workbook`, on `CodecSet` and with a password — take
  `format: SheetFormat?`. nil detects, as the functions without it do; a format skips detection, for a file whose
  content cannot say what it is. A compound file is still refused by name, and a folder is only ever a Numbers
  document. The functions without the argument are unchanged.

### Announced for 2.0.0

The [API stability policy](docs/api-stability.md) announces a major release one minor release ahead. 2.0.0 will make
two source-breaking changes. Neither has an old name that could be deprecated first without a warning on every
ordinary call, so they are announced here instead.

- **In async code, `read`, `inspect`, `write` and `convert` will be async and need `await`.** `Workbook` and
  `CodecSet` gain async versions under the same names, as do the password forms, `decrypt` and `encrypt`, and Swift
  picks them inside an async function; the compiler finds each call and offers the fix. They will stop with
  `CancellationError` when their task is cancelled, never after a file has been replaced. Synchronous calls and the
  initializers stay as they are, and still run to completion on a cancelled task.
- **`read(contentsOf:options:)` → `read(contentsOf:format:options:)`.** `format:` gains its default of nil, and the
  functions without it — `read`, `inspect` and `Workbook(contentsOf:)`, on `Workbook`, on `CodecSet` and with a
  password — are removed. Every call compiles unchanged; only a reference to one of them as a value by its full name,
  such as `Workbook.read(contentsOf:options:)`, needs the new name.

## [1.1.1] — 2026-09-24

### Fixed

- Keep a single filter owner when a named table covers the same range as a sheet filter. XLSX places the criteria and sort in the table and avoids Excel's repair of the duplicate; ODS writes one named database range that LibreOffice can convert without recreating the duplicate.
- Qualify sheet-local cell and range names in XLSX and the base address of ODS named ranges. Excel now opens the kitchen-sink workbook without removing its local name.
- Read table-owned filter criteria and sort back into the sheet view when it is the sole table, so a round trip retains the modelled behavior. Numbers continues to warn explicitly where its format cannot carry tables, filters or sheet-local names.

## [1.1.0] — 2026-09-23

### Fixed

- **Malformed ZIP64 metadata is rejected without terminating the reader.** The shared ZIP parser
  checks 64-bit values, file ranges and the remaining expanded-size budget before conversion or
  addition. Probe and read paths now return an ordinary rejection for impossible declarations;
  valid ZIP64 archives remain supported. Boundary cases are covered by regression tests and fuzzing.

### Documentation

- Align security and contribution policies with 1.x; distinguish supported deployment targets from CI test targets
  and limit F3 opaque-part preservation to same-format whole-workbook XLSX/XLSM saves.
- Update rich-text, run-link, chart/shape, print and pivot explanations. Replace the old interoperability sweep with
  a reproducible, asserting nine-direction measurement and generated guide.
- Separate unported openpyxl tests from missing APIs, record Numbers fixture provenance, include upstream MIT
  licence texts, and check current policies, generated guides and fixture metadata in CI.
- Normalise fixture author metadata and remove the absolute local path from the chart-sheet specimen.

## [1.0.0] — 2026-09-16

SwiftSheets' first stable release. The public API now follows the documented 1.x stability policy. This release also
closes the gaps found by the final Excel and Numbers application-level checks.

What the Swift Package Index's first builds of 0.28.0 showed (spec Appendix B.96), and a CI job so that it cannot
happen again unnoticed (Appendix B.97).

### Added

- **A WebAssembly build in CI.** Every product is built for WASI on every push, with the swift.org toolchain and the
  Wasm SDK of the same version. The suite is not run there.

### Fixed

- **Excel-authored advanced content survives a changed round trip** (spec Appendix B.103). Excel-made workbooks
  containing SmartArt, grouped shapes, a Japanese threaded-comment mirror, phonetic display settings and real
  `<rPh>` reading runs now open after SwiftSheets rewrites them. The writer removes the preserved thread relationship
  before generating
  its replacement, emits Excel's compatibility workbook children in their required position, registers every cell
  style dependency before writing the indexed tables, and recognises localised thread mirrors by their synthetic
  `tc={…}` author. Excel for Mac opened the result without repair, drew both objects and showed all three messages.
- **Generated pivot tables now open and refresh in Excel itself** (spec Appendix B.102). A pivot field whose cache
  has no saved members now carries the default item Excel needs while it builds the cache on open. Without it,
  Excel for Mac quit while opening the generated workbook. With it, Excel opens all 17 probe pivots without repair,
  follows a source edit on Refresh, saves and reopens, and SwiftSheets reads the saved caches back.
- **Function names cross the XLSX/ODS boundary through an exact allow-list** (spec Appendices B.100–B.101).
  This includes Excel's Japanese `JIS` formula (`DBCS` in OOXML, `JIS` in OpenFormula), the legacy statistical
  aliases, `FORMULATEXT`/`FORMULA`, `SKEW.P`/`SKEWP`, and the standard OpenFormula functions for which OOXML
  requires `_xlfn.`. Unknown `_xlfn.` calls now keep their cached value with a cell-specific warning on ODS
  conversion instead of being written under a false OpenFormula name. Numbers uses its own measured registry;
  unsupported functions still keep the cached value and warning, matching Numbers 15.3.1's Excel import.
- **Numbers now draws and preserves written font colours** (spec Appendix B.98). The writer supplied
  `font_color`, which SwiftSheets and numbers-parser read, but current Numbers ignored it, drew black text and removed
  it on save. The writer now supplies the matching character fill Numbers uses as well; a Numbers 15.3.1 resave is
  the regression judge.
- **Numbers draws Excel date literals and Japanese yen correctly** (spec Appendix B.99). Excel's double-quoted date
  words are translated to CLDR quoting instead of displaying the quote marks, and a bare `¥` maps deterministically
  to JPY instead of sometimes becoming Chinese yuan. Numbers 15.3.1's formatted values are the regression judge.
- **SheetEncrypt builds for WebAssembly.** Its password-protected `write(to:as:options:password:)` asked for an atomic
  write, which WASI does not have; it now writes directly there, as the plain `write(to:as:)` always has.
- **SheetCore finds the C library on Android.** The three files that call `open`, `read` and `stat` themselves import
  the Android SDK's module. Android is not yet a listed platform: this is the first step, checked by the index's build.

## [0.28.0] — 2026-09-13

What the two applications that depend on the library found when they moved to 0.27.0 (spec Appendix B.92), and two
peaks that had grown at ten million cells (Appendices B.93 and B.94). Two changes compile unchanged and behave
differently: reading row 0 or column 0 now stops, and a read stopped at `ReadOptions.cellLimit` gives the new warning
kind `truncated`. Both are under *Changed* and in [Migrating to 1.0](docs/migrating-to-1.0.md).

### Added

- **`ConversionWarning.Kind.truncated`.** A read that stops at `ReadOptions.cellLimit` gives it, about the sheet, in
  XLSX, ODS, Numbers and delimited text, so a caller refusing oversized files checks the kind rather than the wording.
- **`SourceInfo.isVerifiedVersion`** says whether a Numbers document's declared version lies in the range this release
  was verified against; it is nil for the other formats and for a version that does not parse. It is on
  `WorkbookSummary.producer` too, so a row-by-row reader, which has no warnings, can ask `inspect` first.
- **`CodecSet.streamingReader(contentsOf:format:limits:csv:)`** and `StreamingReader(contentsOf:format:limits:csv:)`:
  a file walked row by row takes a format, as bytes already could. A compound file is still refused by name, and a
  folder is only ever a Numbers document. The SheetDecrypt form with a password is unchanged.
- **`CivilDate(serial:epoch:)`** is the day `CellValue(serial:epoch:)` gives, and nil for a time of day, NaN or an
  infinity.

### Changed

- **Reading row 0 or column 0 stops, as writing there already did.** The integer and `CellRef` subscripts, `cell(_:)`,
  `rowDimension(_:)` and `columnDimension(_:)` (with `setWidth(_:ofColumn:)` and `setHeight(_:ofRow:)`, which are built
  on them) and `CellRef.columnName(_:)` stop on a number below 1. A `- 1` left over from before 0.23.0 used to read an
  empty cell, and `columnName(0)` put `$$2:$$4` into a formula. Text that does not parse still answers nil, as does
  `columnName(validating:)`, and a malformed file never stops the process.
- **A read stopped at `ReadOptions.cellLimit` gives `truncated` instead of `degraded`**, with the subject `sheets` and
  the same wording in every reader. A `switch` that lists every case of `ConversionWarning.Kind` needs the new one.

### Fixed

- The ODS writer's warning for a filter it drops names the sheet's column. It printed the filter's offset as a column,
  so a filter on the first column of C1:E9 read "the filter on column ".
- The migration guide names the per-format row-by-row readers and writers that became internal in 0.20.0 and where
  their callers go, and says that `tableNames(inSheet:)` answers `[String?]`.

- **A row-by-row read of a large XLSX file no longer holds an empty furigana slot for every shared string** (spec
  Appendix B.93). The shared-string parser kept one of about 80 bytes per string whether or not it had furigana, and
  the row-by-row reader never read them: ten million cells with a hundred thousand strings peaked at 34.7 MB, and now
  peak at 19.6 MB in the same 10.2 s (the old and the new build run alternately five times each).
- **A whole read of a large ODS file no longer sorts every cell to find external links** (spec Appendix B.94). The scan
  that numbers the documents formulas refer to built an array of every cell of each table: ten million cells peaked at
  1,339 MB in 27.5 s, and now peak at 1,091 MB in 25.3 s (the old and the new build run alternately five times each).

### Performance

- **The performance record is measured again with Swift 6.4 (Xcode 27, macOS 27).** At a million cells it follows
  the speed-ups of 0.27.0: reading XLSX takes 1.47 s at a 213 MB peak (3.76 s and 201 MB in the Swift 6.3.3 record),
  and eight sheets side by side 0.65 s at 229 MB (1.45 s and 228 MB). At ten million cells every operation is faster.
  Some whole-model operations there peak higher than the Swift 6.3.3 record says, but the commit that record was taken
  at, built and run alternately with this code on one machine, peaks the same: the difference is the machine's state,
  not the code, apart from the two peaks fixed above.

## [0.27.0] — 2026-09-12

The last minor release before the 1.0 release candidate. Numbers gains pictures, shapes, text boxes, charts, the
print setup and a table's exact position on the canvas. The public surface has its final naming pass, and the
renames under *Changed* break source: each is a compile error at the line to change, mapped in
[Migrating to 1.0](docs/migrating-to-1.0.md). `ReadOptions.cellLimit` now holds for every reader, the codecs read and
write faster with the same bytes, and the documentation is English throughout, with a getting-started guide, a
cookbook whose recipes CI builds and runs, and `llms.txt`.

### Added

- **Pictures, shapes and text boxes in Numbers** (spec Appendix B.83). `sheet.images` and `sheet.shapes` are read
  from a Numbers sheet's canvas — the `TSD.ImageArchive` with its bytes under `Data/`, the `TSWP.ShapeInfoArchive`
  with its text, fill and outline — and written back as canvas objects: a picture becomes a data record and an
  image archive, a shape or a text box a rectangle path with a text storage of its own, every reference into the
  stylesheet declared the way Numbers declares it. Numbers places objects at a point, so an anchor reads back as
  `.absolute`; a cell anchor is written by summing the first table's rows and columns. Only the rectangle and the
  text box are drawn as measured — any other geometry is written as a rectangle and named (`degraded`), as is a
  text alignment. The reader's report for what stays out (a chart, a movie, a group, a picture that is not PNG /
  JPEG / GIF) is unchanged. ODS furigana was measured and stays reported: LibreOffice Calc discards `text:ruby`
  in a cell (spec Appendix B.70).

- **The print setup in Numbers** (spec Appendix B.84). The sheet archive's own words are read and written:
  orientation, scale, margins, the first page number and the odd header / footer in Numbers' three zones (`&L`,
  `&C`, `&R`). `&P` becomes Numbers' page number — drawn in the centre of the footer, and said so when it was
  asked for elsewhere; other codes are dropped and named; even / first-page variants are dropped. The paper
  size, fit-to-pages, the print area, title rows and page breaks stay reported, now each by name. A Numbers
  document reads back with the footer Numbers prints (`&C&P`) and its scale (72 %).

- **Where a table stands on a Numbers canvas** (spec Appendix B.85). `Table.position` (a `CanvasPoint` in points)
  is read exactly and written back; `sheet.addTable(named:at:)` places one. A table with a non-default `anchor`
  goes on the default 98 × 20 pt grid, and one with neither goes below the previous table as before.

- **The paper and the title rows in Numbers** (spec Appendix B.86). The paper size goes onto the document (one per
  document; a sheet asking for another is said so) and comes back; title rows / columns from row 1 / column 1
  become the first table's header rows / columns repeated on every printed page. The print area and page breaks
  have no place and stay reported.

- **Ten shape geometries in Numbers** (spec Appendix B.87): rectangle, rounded rectangle, ellipse, diamond,
  triangle, the four arrows and a line are drawn as bezier paths and recognised on the way back. Other presets
  are still rectangles, named with the list of what is drawn.

- **Charts in Numbers** (spec Appendix B.88). `sheet.charts` is read from a Numbers canvas — the kind, title and
  legend, and each series' values, categories and name reference followed back through the chart mediator's
  formulas to the table cells — and written: a column, bar, line or pie chart becomes a chart drawable over the
  template's style preset, with its cached grid, its mediator and its registration with the calculation engine.
  Numbers opens the written chart, saves it again and exports it to Excel with the chart intact (judged). `Chart`
  gains `frame` (a `CanvasRect` in points); the XLSX and ODS writers place a chart that
  only has a frame over the cells it covers. A chart whose data is not linked to a table stays reported.

### Changed

The last look at the public surface before 1.0 (spec Appendix B.89). Each change is a rename or a narrowing that the
compiler points at; no alias is kept.

- `SheetImage.Anchor.absolute(x:y:width:height:)` → `SheetImage.Anchor.absolute(CanvasRect)` — one rectangle type
  for a position on the canvas, the one `Chart.frame` already uses.
- `addSparkline(_:data:at:)` → `addSparkline(_:dataRange:at:)`, now with a `CellRef` twin beside the A1 string, and
  `SparklineGroup.Sparkline(dataRange:location:)` → `SparklineGroup.Sparkline(dataRange:at:)` — one label per role.
- `addTable(named:anchor:)` → `addTable(named:at:)` — the same label as the canvas-point form, told apart by type.
- `IconSet.Icon.set` → `IconSet.Icon.setName`, the word `IconSet.name` uses for the same kind of value.
- `PhoneticText.Run.start` and `end` → `PhoneticText.Run.range`, a `Range<Int>` of UTF-16 code units made with
  `Run(_:over:)`. The reader clamps a file whose `eb` comes before its `sb` instead of trapping on it.
- `DataBar.isGradient` → `DataBar.gradient`, the attribute's own word, like `percent` and `reverse`.
- `Alignment.wrapText` → `Alignment.wrapsText` and `Alignment.shrinkToFit` → `Alignment.shrinksToFit` — the two
  imperative Bools 0.24.0's pass missed, spelled the way its `fitToPage` → `fitsToPage` already is. A test now scans the
  whole public surface for the naming rules, so the next one is caught when it is written.
- No longer public, because each answered a codec's question rather than a caller's: `CommentThread.mirrorPrefix`,
  `Chart.anchorOrFrameCells`, `Chart.Kind.drawable` (ask `isDrawable`), `Shape.Geometry.presets` (ask `isPreset`)
  and `DataBar.usesExtension`.
- A shape made with `Shape(_:)` and appended by hand covers cell A1 as a span instead of borrowing a picture's
  `.original` size, so the XLSX and Numbers writers draw it at the same size.
- The warning for preserved parts a conversion cannot carry names what they hold, from the inventory
  (`…; what they hold: pivot 2, slicer 1`); the ODS writer's no longer guesses "charts, drawings, VBA…".
- `Cell.init` takes `thread:` like every other extra; `CanvasPoint` and `CanvasRect` are `Codable`;
  `PreservationSummary` is `Hashable`; assigning `Theme.colors` normalises to `AARRGGBB`, as the initialiser does.

### Fixed

- **`ReadOptions.cellLimit` stops XLSX, Numbers and delimited-text reads too** (spec Appendix B.90). It was documented
  as the cell budget for untrusted input in every format, but only the ODS reader counted. One budget covers the
  workbook, sheets parsed side by side included; a sheet that reaches it keeps the cells read so far and says so
  with a `degraded` warning. With no limit set, nothing is counted.

### Performance

- **XLSX reads and writes a quarter to a third faster** (spec Appendix B.91). Measured on a million cells, the old
  and the new build run alternately five times each at the same time: write 1.54 → 1.09 s and 254 → 214 MB peak,
  read 2.61 → 1.85 s at 216 MB, row-by-row read 1.85 → 1.35 s at 13 MB, row-by-row write 1.84 → 1.51 s at 11 MB,
  open-edit-save 3.87 → 2.59 s and 255 → 211 MB. A cell with the default style is written without hashing its style
  and read without copying one, a number is trimmed only when its ends are not plain ASCII, a read cell is stored
  once, a dense sheet's rows are written straight from its extent, dated cells share one style per format, and the
  writers' style caches are bounded. The bytes written are unchanged.
- **ODS, CSV and Numbers too** (spec Appendix B.91), measured the same way: write ODS 3.39 → 2.25 s, row-by-row
  write ODS 3.52 → 2.50 s, read ODS 3.59 → 3.16 s, read CSV 1.76 → 1.32 s, row-by-row read CSV 1.31 → 0.87 s, write
  CSV 0.88 → 0.65 s, write Numbers 3.90 → 2.20 s, row-by-row write Numbers 3.57 → 3.07 s, each at the peak memory it
  had. The ODS writer works out a cell's style facts once per style, delimited text tests its rules on bytes with one
  locale, and the Numbers writer encodes an integer without long division and its style keys once per style.
- **Fewer copies in the model's own cells** (spec Appendix B.91): a cell a reader or an append creates is made without
  comparing the default style with itself, and delimited text reserves its table for the fields it parsed. Building
  the model 0.57 → 0.47 s at 203 MB; read CSV 1.27 → 1.12 s and 238 → 165 MB peak; the XLSX, ODS and Numbers readers
  5–7% faster at the same peak.

## [0.26.0] — 2026-09-11

The remaining entrances the 2026-09-10 review proposed are all in: shapes and text boxes, sparklines, threaded
comments, a link on part of a cell's text, Excel 2010's conditional-format extension, the sheet view's remaining
words and the calculation mode, an inventory of preserved parts, and the external-link list — plus the tab colour
in ODS. Every addition is additive; existing calls are unchanged.

### Added

- **Shapes and text boxes.** `Shape` — a preset geometry (`.rectangle`, `.rightArrow`, `.line`, … any of OOXML's
  187 presets by name, or `.textBox`), text with one font and alignment, a solid fill, an outline and an anchor —
  lives in `sheet.shapes`; `addShape(_:over:)` and `addTextBox(_:over:font:)` place one. XLSX reads `xdr:sp` /
  `xdr:cxnSp` and writes them back into the same drawing under the as-read rule (untouched: byte for byte; added:
  spliced; changed: rebuilt); ODS reads and writes `draw:custom-shape`, `draw:line` and `draw:text-box`. SmartArt
  and groups of shapes are not modelled: they stay bytes, and are named when a rebuild drops them. Numbers reports
  shapes as dropped (spec Appendix B.75).

- **Excel 2010's conditional-format extension.** `DataBar` gains `negativeColor`, `axisColor`, `axisPosition`,
  `direction`, `isGradient` and `borderColor`; `IconSet` gains `customIcons`. XLSX folds the `x14:` extension into
  the rules on read — a data bar LibreOffice wrote is no longer "a rule the model could not say" — and writes
  the extension back beside the rules with fresh ids. ODS carries what its data bar can say and reports custom
  icons (spec Appendix B.82).
- **A link on part of a cell's text.** `TextRun.hyperlink` carries the links ODS and Numbers hang on runs of
  text, so a cell with several links reads as rich text with each link on its run (the cell's own `hyperlink` is
  still the first); both formats write them back run by run. Excel holds one link per cell: its writer keeps the
  cell's own or the first run's and reports the rest (spec Appendix B.81).
- **Threaded comments.** `cell.thread` holds a `CommentThread` — the opening comment, its replies, whether it is
  resolved, and when — beside the note. XLSX reads Excel's threadedComments and persons parts (hiding the
  "[Threaded comment]" mirror note older readers see), keeps them byte for byte until a change, and then
  regenerates the parts with each person's id kept. ODS and Numbers write the conversation as a note and report
  the substitution (spec Appendix B.80).
- **Sparklines.** `sheet.sparklines` holds `SparklineGroup`s (line / column / win-loss, colours, the points shown,
  empty-cell handling, one or more sparklines each drawing a range into a cell); `addSparkline(_:data:at:)` adds
  one. XLSX reads and writes the `x14:sparklineGroups` extension (untouched: byte for byte), ODS reads and writes
  LibreOffice's `calcext:sparkline-groups`. Numbers reports them as dropped (spec Appendix B.79).
- **An inventory of what the model does not represent.** `preservationSummary.parts` counts the preserved
  material by kind (`PreservedPartKind`: `.smartArt`, `.vbaProject`, `.slicer`, `.externalLink`, `.embeddedObject`, …) — the answer to
  "what will a conversion drop?" before any write. Parts the model read (a sheet's drawing and its charts, the
  theme, the notes) are not listed (spec Appendix B.77).
- **The other workbooks the formulas refer to.** `wb.externalLinks` lists them (`ExternalLink`: the number the
  formulas use, the file, the sheet names) — from OOXML's link parts, or from the documents ODS formulas name.
  Values are never resolved (spec Appendix B.78).
- **The sheet view's remaining words, and the calculation mode.** `SheetView` gains `showsRowColumnHeaders`,
  `showsZeros`, `rightToLeft`, `topLeftCell` and `kind` (normal / page layout / page-break preview);
  `CalculationSettings.calcMode` is `<calcPr calcMode>` (auto / autoNoTable / manual). XLSX reads and writes all
  of them; ODS carries them through LibreOffice's settings (`ShowGrid`, `ZoomValue`, `AutoCalculate`, …) and the
  table style's writing mode, and reports the view kind as not carried (spec Appendix B.76).
- **ODS carries the tab colour.** `sheet.tabColor` is written as `table:tab-color` on the table style — the
  attribute ODF 1.3 defines and LibreOffice writes — and read back; a theme colour is resolved to RGB first. The
  "ODF 1.3 has no tab colour" warning is gone, and the all-features workbook now returns 8 warnings for ODS, not 9
  (spec Appendix B.74).

## [0.25.0] — 2026-09-11

What the model could not read from a file until now, it reads: an XLSX file's pictures, charts, theme and furigana,
an ODS file's pictures and charts — and charts can be written into ODS. Every one of these is additive
(spec Appendices B.69–B.73); the one change to existing code is that three lists (`Chart.Kind`,
`SheetImage.Format`, `DateEpoch`) are structs now, so a `switch` over them needs a `default`. Untouched pictures,
charts and theme parts are still written back byte for byte.

### Added

- **ODS pictures and charts are read, and charts are written** (B.73). A source ODS's pictures (`draw:frame` in a
  cell, or among the sheet's `table:shapes` for a fixed position) fill `sheet.images`, and its chart objects
  (`Object N/`) fill `sheet.charts` — every class read, the four the writers draw by name; both are written back as
  fresh parts, so the "not re-linked" warning is left for embedded objects that are not charts. `addChart` now
  writes a chart document into ODS instead of dropping the chart; LibreOffice carries it into XLSX.

- **Pictures and charts are read** (B.72). An opened XLSX file's drawing fills `sheet.images` and `sheet.charts`:
  one-cell, two-cell and absolute anchors (`SheetImage.Anchor.absolute`, in points), PNG / JPEG / GIF media,
  every chart kind (the four the writers draw by name, the rest by their element as `Chart.Kind(rawValue:)`),
  titles, legends and series with their references — a series name held as a reference is
  `Chart.Series.nameReference`. Untouched, the drawing and its parts are written back byte for byte; an added
  picture or chart is spliced in beside them; a change or a removal rebuilds the drawing from the model, and
  what the drawing held that the model cannot say (shapes, pictures in other formats) is reported as dropped.

- **The theme is read, and colours resolve through it** (B.71). `Workbook.theme: Theme?` holds the twelve scheme
  colours and the two scheme fonts of an XLSX file's theme part (nil for a new workbook, which resolves as
  `Theme.office`), and `wb.rgb(of:)` answers the ARGB a `Color` stands for — a theme colour with Excel's tint rule
  applied, an indexed colour through the file's palette or the legacy one. An untouched theme part is written back
  byte for byte; a changed `wb.theme` regenerates it. The ODS and Numbers writers now write the resolved RGB where
  they used to write black and report "theme/indexed colours written as default".

- **Furigana travels** (B.70). `Cell.phonetic: PhoneticText?` holds the phonetic guide Excel shows above a cell's
  text — the readings run by run with their UTF-16 spans, the conversion kind, the alignment and the font. The XLSX
  reader takes `<rPh>` / `<phoneticPr>` from shared and inline strings (openpyxl skips them; this is the one
  deliberate step past its behaviour), the writer puts them back in the shared-string table, where the same text
  with and without readings is two entries as in Excel's own files. The ODS and Numbers writers report the guides
  as dropped and keep the text.

### Changed

- **Three lists that will grow are structs, not enums** (B.69). `Chart.Kind`, `SheetImage.Format` and `DateEpoch` are
  `RawRepresentable` structs with the same static members (`.column`, `.png`, `.mac1904` …), so a kind, a format or
  a date origin can be added without breaking a `switch` — which is what reading charts and pictures from files, and
  ODF's free date origin, need. Every spelling is unchanged; a `switch` over one of them now needs a `default`.
  `Chart.Kind.drawable` / `isDrawable` name the four kinds the writers draw; a chart of another kind is reported as
  dropped instead of written as an empty part. `DateEpoch(origin:)` carries any origin: the ODS reader keeps a
  `table:null-date` that is neither 1899-12-30 nor 1904-01-01 instead of reading it as 1900 with a warning, the ODS
  writer writes it back, and the XLSX and Numbers writers re-base such an origin onto 1900 and say so (the model's
  dates are civil dates, so they land on the same day).

## [0.24.0] — 2026-09-11

The consistency pass of the 1.0 API review: six groups of naming rules made uniform (spec Appendices B.62–B.67),
plus the `selectedRanges` rename 0.23.0 announced but did not ship. Names and labels only, no compatibility aliases;
the five places where behaviour changed are named in their entries.

### Changed

- **`cell(at:)` and `removeCell(at:)` lose the `at:`** (B.62). `sheet.cell(ref)` stands beside `sheet.cell("B2")`, the
  way `merge(_:)`, `range(_:)` and `isMerged(_:)` already were. `style(at:)` and `setStyle(at:_:)` keep their label: the
  method name says nothing about a cell, so the label does. `addImage(_:at:)` and `subscript(cell:)` are unchanged.

- **Same operation, same word; same role, same label** (B.63). `CellRef.offset(rows:columns:)` → `shifted(rows:columns:)`
  (the word `CellRange` already used); `CellRange.shrunk(right:bottom:left:top:)` → `shrunk(right:down:left:up:)` (the
  labels `expanded` already used); `CodecSet.streamingWriter(url:format:)` and `StreamingWriter(url:format:)` →
  `(to:as:)` (the labels `write(to:as:)` and `withStreamingWriter(to:as:)` use); `streamingReader(data:)` →
  `streamingReader(_:)` (as `read(_:)`); `SheetFormat.detect(from:)` and `detect(from:filename:)` → one
  `detect(_:filename:)`, the shape `probe(_:filename:)` has, and `detect(in:)` is no longer public.

- **Bool properties read as assertions** (B.64). Twenty-eight imperative spellings become the predicate form the other
  forty-five already had: `includeStyles` → `includesStyles`, `includeBOM` → `includesBOM`, `allowBlank` → `allowsBlank`
  (and the `list(choices:over:allowsBlank:)` label), `preserveUnknownParts` → `preservesUnknownParts`, `countCells` →
  `countsCells`, `showGridLines` → `showsGridLines`, `showValue` → `showsValue`, the six `show…` flags of
  `TableStyleInfo` / `PivotStyleInfo`, `showRowGrandTotals` / `showColumnGrandTotals` / `showAll` / `refreshOnLoad` on the
  pivot types, `showInputMessage` / `showErrorMessage` / `hideDropDown` on `DataValidation`, `lockStructure` /
  `lockWindows` / `lockRevision` on `WorkbookProtection`, `useWildcards` / `useRegularExpressions` / `useFirstPageNumber` /
  `linkToSourceData` / `fitToPage`. File attributes are unchanged.

- **One name per thing, continued** (B.65). `values(in:)` (documented as "same as `rows(in:)`") and `Sheets.names`
  (the same array as `Workbook.sheetNames`) are gone. `freezePanes(at:)` is gone: `freezePanesA1 = "B2"` is the string way
  in, and assigning `"A1"` clears like nil. The print settings' string twins are settable properties instead of getter
  plus setter method: `printTitles` + `setPrintTitles(_:)` → `printTitlesFormula: String?`, `printAreaFormula` +
  `setPrintArea(_:)` → `printAreaFormula: String?` (nil when unset, where it was `""`); `setPrintTitleRows(_:)` and
  `setPrintTitleColumns(_:)` are gone — assign `printTitleRows` / `printTitleColumns` or the formula.

- **What Swift can say with a type is said with a type** (B.66). `hashValue: String?` on `SheetProtection`,
  `WorkbookProtection` and `ProtectedRange` — the name `Hashable` owns — is `saltedHash`. `validationError() -> String?`
  on `StructuredTable` and `PivotTable` is `validate() throws` (`SheetError.invalidWorkbook` carries the reason). The
  `ExcelDate` namespace is gone: `CellValue(serial:epoch:)`, `cellValue.serial(epoch:)`, `CellValue(iso8601:)`,
  `cellValue.iso8601`, `civilDateTime.serial(epoch:)`, `civilDate.serial(epoch:)`, `Duration(serialDays:)` and
  `duration.serialDays` replace `fromSerial` / `toSerial` / `durationFromSerial` / `fromISO8601` / `toISO8601`. Five
  properties whose schema closes the set are enumerations instead of strings: `Font.vertAlign` →
  `verticalAlignment: Font.VerticalAlignment?` (also on `DifferentialFont`), `Font.scheme: Font.Scheme?`,
  `ConditionalFormattingRule.timePeriod: TimePeriod?`, `StructuredTableColumn.totalsRowFunction: TotalsRowFunction?`,
  `DynamicFilter.kind: Kind`. Files are written with the same values; a value outside the schema is dropped on read
  and reported — `hasUnmodelledFilters` / `hasUnmodelledConditionalFormats` on the sheet, a `dropped` read warning
  naming the column for a totals-row function — never guessed at.

- **Plumbing leaves the public surface** (B.67). `CRC32`, `ZipInspection`, `TextEncodingSniffer`, `OOXMLEscape`, `Units`,
  `CellPixels`, `TextWidth`, `LegacyPasswordHash` and `ModernPasswordHash`, with `Table.cleanMergedRange(_:)`,
  `WriteResult.suggest(from:target:options:)`, `Workbook.noteUnmodelledODFFeatures(_:)` and `UnopenableInput.probe(in:)`,
  are `package` — the codecs' tools, not a caller's. `setModernPassword(_:spinCount:)` keeps its default of 100,000 as a
  literal. The last three abbreviations become words: `SheetFormatProperties.baseColWidth` → `baseColumnWidth`,
  `defaultColWidth` → `defaultColumnWidth`, `PivotLocation.firstDataCol` → `firstDataColumn`.

- **"A1" leaves the names** (B.68). `freezePanesA1` and `autoFilterA1` are gone — assign `freezePanes = CellRef("B2")`
  and `autoFilter = CellRange("A1:D9")`. The getters that render A1 notation are the address family: `CellRef.a1` and
  `CellRange.a1` → `address`, `absoluteA1` → `absoluteAddress`, `qualifiedA1` → `qualifiedAddress`, `Sheet.dimensions`
  and `Table.dimensions` → `extentAddress`. And the ISO 8601 initialisers agree: `CivilDate(iso:)`, `TimeOfDay(iso:)`
  and `CivilDateTime(iso:)` → `(iso8601:)`, as `CellValue(iso8601:)` and the `.iso8601` getters already were.

### Fixed

- `SheetView.sqref` is now really `selectedRanges`. 0.23.0's notes, the spec (Appendix B.60) and the commit that
  renamed the other abbreviations all said `SheetView.sqref` → `selectedRanges`; the property itself stayed `sqref`,
  and the one test that looked at it expected the old name. A new contract test
  (`APIContractTests.everyRenameTheChangelogAnnouncesExistsInTheCode`) checks every `old` → `new` rename in the
  newest CHANGELOG section against the code, so a promised name that does not exist fails before the tag.

## [0.23.0] — 2026-09-10

The last seven items of the 1.0 API review, each its own commit and spec appendix (B.54–B.60), and the change of
cell numbering that came out of reviewing them (B.61). No compatibility
aliases: a name that stays at 1.0 stays for good, so the old ones go now. Every change is a rename or a typed
replacement; no file output changes.

### Changed

- **Cell coordinates are the numbers the sheet shows — 1-based** (B.61). `CellRef(row: 1, column: 1)` is A1;
  `sheet[1, 2]` is B1; `insertRows(at: 2)` inserts above row 2, as Excel's own command does. This reaches every
  integer that names a cell, row or column: `CellRef`, `CellRange`, `RangeBounds`, the subscripts, the
  dimension dictionaries and their accessors, insert/delete, groups, print titles, `autofitColumn`, `append([Int:…])`,
  `Table.anchor`, `nextAppendRow`, `StreamedRow.index`, `columnName(_:)` (1 → "A"), `columnIndex(_:)` ("A" → 1),
  `maxRow` (1,048,576) and `maxColumn` (16,384). Positions in Swift collections stay 0-based: `sheets[i]`, pivot field
  indices, the `table:` argument of a streaming read, and every returned array (`values(width:)` index 0 is column A).
  `rowNumber` is gone — it is `row`. `FilterColumn.column` is renamed `columnOffset` (an offset, unchanged in value);
  `RangeView`'s relative subscript is `view[rowOffset:columnOffset:]`. `rowBreaks` / `columnBreaks` keep the file's
  own `<brk id>` values.
  **The compiler will not find this migration for you**: `ws[r - 1, c - 1]` still compiles and reads the row
  above, and `array[cell.column]` still compiles and traps on the last column. Read every `- 1` and `+ 1` around
  a `CellRef` and remove it; a write to row 0 or column 0 now stops with a message.
- **Fixed:** an ODS file declaring more `<table:table-column>` elements than a sheet has columns, with a width or
  hidden flag on the ones past the end, trapped while reading. They are ignored now, as the spec promises.
- **How a formula cell is read is an enum, not a Bool** (B.54). `ReadOptions(dataOnly: true)` →
  `ReadOptions(formulaCells: .cachedValues)`; the same on `StreamingReadOptions` and `Workbook`. The default is
  `.formulas`. Under `.cachedValues` a formula the file never computed reads as an empty cell — the readers already
  did this; it is now written down and tested.
- **Three model names** (B.56): `ExcelTable` → `StructuredTable` (`structuredTables`, `addStructuredTable`,
  `structuredTable(containing:)`, `StructuredTableColumn`) because the ODS codec writes and reads it too;
  `Cell.comment` → `Cell.note` (the type stays `CellNote`, the list stays `Sheet.notes`), leaving "comment" to
  Excel's threaded comments; `Top10Filter` → `RankFilter` and `FilterColumn.top10` → `rank`.
- **Number-format constants say what they are** (B.57). Thirty-four openpyxl-style names become eighteen:
  `number`, `numberTwoDecimals`, `numberThousands`, `numberThousandsTwoDecimals`, `percent`, `percentTwoDecimals`,
  `scientific`, `isoDate`, `isoDateTime`, `time24`, `time24Seconds`, `time12`, `time12Seconds`, `minutesSeconds`,
  `elapsed`, plus `general` and `text`. No surviving string changed. The locale-shown builtins (`dateXLSX14` …) are
  reached by `builtinCode(14)`; the currency and locale-flavoured ones are written as codes.
- **One name per value** (B.58): `CellValue.dataType` / `Cell.dataType` (openpyxl's letter) are removed — switch on
  the case; `pythonString` folds into `stringValue` with identical output; the global `Formula("=…")` becomes
  `.formula("=…")` on `CellValue`.
- **`Sheet.tabColor` is a `Color?`** (B.59), not a hex `String?`: `Color(hex: "1072BA")`, and a theme or indexed tab
  colour from a file no longer reads as nil.
- **Abbreviations are words** (B.60): `CellRef(row:column:)`, `.column`, `.maxColumn`, `offset(rows:columns:)`,
  `CellRange(minRow:minColumn:maxRow:maxColumn:)`, `.minColumn` / `.maxColumn`, `size.columns`, `.columns`,
  `shifted` / `shift` / `moveRange(…columns:)`, `RangeBounds(minColumn:…)`, `RangeView[row:column:]`;
  `SheetView.sqref` → `selectedRanges` (still a String).

### Added

- `DataValidation.list(choices:over:allowBlank:rejects:)` builds a dropdown from the choices themselves, and
  `listChoices` reads them back (B.55). It returns nil for what an inline list cannot hold — a comma or a double
  quote in a choice, no choices, or more than `inlineListLimit` characters — and the range-sourced `list(_:over:)`
  is the way round that. The ODS and Numbers writers now take the inline spelling from the model instead of parsing
  it themselves.

## [0.22.0] — 2026-09-10

### Changed

- **A refusal says which kind of refusal it is** (Appendix B.52). Four failures used to arrive as
  `SheetError.unsupportedFeature(String)`, told apart only by reading the message. Each now has its own case:

  | it was | it is now |
  |---|---|
  | `unsupportedFeature("the OOXML package is encrypted …")` | `unopenable(.encryptedOOXML)` |
  | `unsupportedFeature("the ODF package is encrypted …")` | `unopenable(.encryptedODF)` |
  | `unsupportedFeature("the Numbers document is password-protected …")` | `unopenable(.encryptedNumbers)` |
  | `unsupportedFeature("an OLE compound file: the legacy .xls …")` | `unopenable(.legacyCompoundFile)` |
  | `unsupportedFeature("no codec for .ods is in this CodecSet …")` | `noCodec(for: .ods)` |
  | `unsupportedFeature("the ODF entry is encrypted with Blowfish CFB …")` and the other protection refusals of `SheetDecrypt` / `SheetEncrypt` | `unsupportedEncryption(detail:)` |

  `unsupportedFeature(String)` keeps everything that is a limit of a format or of the environment — a second sheet
  in delimited text, a Numbers table past its row and column caps, text an encoding cannot carry, a row-by-row
  write on WASI. The messages themselves are unchanged, so code that shows `error.description` (or
  `localizedDescription`) shows what it showed before, less `unsupportedFeature`'s `unsupported: ` prefix. Code
  that matched on `case .unsupportedFeature` for an encrypted file, a missing codec or an unsupported cipher has to
  match the new case; code that switches exhaustively over `SheetError` has three more cases to answer for.
  `passwordRequired` was considered and rejected: it would name a remedy that works for two of the four
  (a password cannot open a protected Numbers document or a legacy `.xls`).

- **An encrypted package says so before the set is asked for a codec.** `CodecSet.read` and `CodecSet.inspect`
  used to find ODF and Numbers encryption inside the codec, so an encrypted `.ods` given to a set without the ODS
  codec answered "no codec for .ods" while `streamingReader`, which probes first, answered "encrypted". All three
  now answer `unopenable(.encryptedODF)` whatever the set holds. Naming a format explicitly (`read(_:format:)`)
  is unchanged: the codec named finds the encryption in its own package.

- **Changing a style is `setStyle`, taking one is still `style`** (Appendix B.53). `sheet.style("A1")` returned a
  style and `sheet.style("A1") { … }` changed one — the same name for both. The six changing declarations on
  `Sheet` and `Table` become `setStyle(at:_:)`, `setStyle(_:_:)` and `setStyle(_ range:_:)`, which is how every
  other editor in this library is named (`setRowDimension`, `setColumnDimension`, `setWidth`, `setHeight`). The
  four reading declarations keep the name `style`, and `sheet[cell: "A1"].style` is unchanged. There is no
  compatibility alias: `sheet.style("A1:D1") { … }` becomes `sheet.setStyle("A1:D1") { … }`.

- **An A1 string that will not parse now stops where it changes something, and returns a default where it only
  reads** (Appendix B.53). The model used to answer five different ways, so the same typo crashed at one entry
  point and silently wrote nothing at another. Ten entry points change: `removeCell(_:)`, `moveRange(_:rows:cols:)`,
  `unmerge(_:)`, `setColumnDimension(_ name:_:)` (with `setWidth(_:ofColumn:)`), `groupColumns(_:_:outlineLevel:hidden:)`,
  `addExcelTable(named:over a1:styleInfo:)`, `addConditionalFormatting(_:over sqref:)`, `freezePanes(at:)`,
  `freezePanesA1` and `autoFilterA1` used to do nothing, or — for the freeze — quietly clear it; they now stop with a
  message naming the string. `addImage(_:at:)` and `addImage(_:over:)` already stopped, on a bare `!`; they now say why.
  The four that take a defined-name formula as a file saves it — `setPrintArea(_:)`, `setPrintTitles(_:)`,
  `setPrintTitleRows(_:)`, `setPrintTitleColumns(_:)` — stay lenient and drop what will not parse: a workbook whose
  print area reads `MySheet!#REF!` has to open.
  Reading (`sheet["A1"]`, `style(_:)`, `rows(in:)`, `column(_:)`, `isMerged(_:)`, `columnDimension(_:)` …) is
  unchanged and still answers with nil, an empty array, false or the default. **`""` and `nil` keep meaning
  "clear"** — `freezePanes(at: "")`, `setPrintArea(nil)`, `freezePanesA1 = nil` and the rest behave as before.
  Validate strings that come from a person with `CellRef(_:)` / `CellRange(_:)`, which return nil rather than stopping.

- **`Sheet.addExcelTable(named:over a1:styleInfo:)` returns `String`**, not `String?`. The Optional only ever meant
  "that range did not parse", which is now a programming error.

### Added

- **`SheetFormat.productName`** is public — `.ods` → `"SheetODS"` — so a caller that catches `noCodec(for:)` can
  name the product to link in its own words.

## [0.21.0] — 2026-09-10

### Changed

- **A row-by-row write reaches the destination only when it finishes** (Appendix B.51). Every format's
  `StreamingWriter` — `StreamingWriter(url:)` and `codecs.streamingWriter(url:)` alike — now writes into a
  temporary file beside the destination and renames it over only when `close()` completes. A row that cannot be
  serialized, a `close()` that fails half way, a writer let go of without closing: the file that was already there
  is exactly as it was, and a destination that did not exist does not appear. Arguments are unchanged. Code that
  read the destination while rows were still arriving now has to wait for `close()`, and the destination's
  directory must exist (none is created) and hold a plain file — a directory or a symbolic link is refused.

- **`StreamingWriter.close()` returns a `StreamingWriteResult`** instead of `Void`, and its result is not
  discardable: keep it (`let result = try writer.close()`) or discard it explicitly (`_ = try writer.close()`).
  The result carries the format written and the warnings as of the save; `writer.warnings` still reads the
  running list. Assigning the call to a `Void` no longer compiles.

- **The first failure ends a writer.** After a failed `append` or `addSheet` — including a refusal the format
  itself raises, such as a second sheet in delimited text — the writer saves nothing: further rows and `close()`
  throw `invalidWorkbook`. Code that caught such a refusal and carried on used to get a file; it now gets the
  error back from `close()` (or from `withStreamingWriter`). Misuse after the end throws rather than trapping.

- **Row-by-row writing to a file is refused on WASI** with `unsupportedFeature`, until the rename this save is
  built on is verified under a WASI runtime. Whole-workbook `write(to:as:)` on WASI is unchanged.

### Added

- **`CodecSet.withStreamingWriter(to:as:sheetName:epoch:csv:_:)`** (Appendix B.51) — rows in a closure, saved when
  the closure returns and cancelled when it throws:
  `try CodecSet.all.withStreamingWriter(to: url, as: .xlsx) { writer in … }`. The closure's own error is what comes
  out, and nothing is saved; the writer belongs to the closure, which may not `close()` or `cancel()` it.

- **`StreamingWriter.cancel()`** — throws the rows away and releases what the format was holding (file handles, an
  ODS writer's spilled rows) now rather than at the next collection. Harmless after a save: a finished file is not
  deleted by cancelling the writer that wrote it.

- **`StreamingWriteResult`** (`format`, `warnings`) and **`StreamingCleanupError`** (`primaryError`,
  `cleanupErrors`) — the second only when cleaning up after a failure fails too, so neither half is lost. Neither
  can be constructed by a caller.

## [0.20.0] — 2026-09-09

### Changed

- **A format is chosen by `Codec` value, and the codecs themselves are package-only** (Appendix B.50).
  `CodecSet` now takes `[Codec]`: write `CodecSet([.xlsx, .csv])` instead of `CodecSet([XLSXCodec.self, CSVCodec.self])`.
  Each product publishes the values it can open — `.xlsx` / `.xlsm` with `SheetXLSX`, `.ods` with `SheetODS`,
  `.numbers` with `SheetNumbers`, `.csv` with `SheetCSV` — so naming a format whose product is not linked is a
  compile error. `codec(for:)` returns a `Codec`, which exposes only `format`; reading and writing stay on the set,
  where detection, the refusals and the warnings live. `SpreadsheetCodec`, `XLSXCodec` / `XLSMCodec` / `ODSCodec` /
  `NumbersCodec` / `CSVCodec`, and every format's streaming reader and writer are no longer visible outside the
  package. Conforming your own type to `SpreadsheetCodec`, `canDecode(_:)`, `NumbersCodec.templateURL` and
  `CSVStreamingReader.pieceSize` have no public replacement. Calling a codec directly used to skip the umbrella's
  ODF-only loss warnings; through the set they are reported, so a migrated call may see warnings it did not before.
  Detection, formats, options, results and the refusal for an unregistered format are otherwise unchanged.

- **Renamed both conversion APIs** (Appendix B.49): `Workbook.convert` and `CodecSet.convert` now take
  `to: destination, as: format` instead of `to: format, output: destination`. The format remains required.
  Read/write options, warnings, suggestions and save behavior are unchanged; old labels no longer compile.

- **Removed both `Workbook.data(as:)` conveniences** (Appendix B.48). Use `try wb.write(as: format, options: options).data`,
  adding `password:` for protected output. Old calls no longer compile. Keep the `WriteResult` to inspect warnings
  and suggestions; serialization and encryption behavior are unchanged.

- File writes and conversions now warn when their `WriteResult` is unused (Appendix B.47), including password-protected
  writes. Inspect the result or explicitly discard it with `_ = try ...`. Builds using warnings-as-errors must
  migrate ignored calls. Data, warnings, suggestions and save timing are unchanged. Conversion labels are updated separately (Appendix B.49).

- **Preservation internals are package-only** (Appendix B.46). `PreservationStore`, `SheetPreservation`,
  `OpaquePart`, `XMLFragment`, `Relationship`, `StyleTables`, `ForeignSheet`, and `Workbook.preserved` /
  `Sheet.preserved` can no longer be accessed by external clients. Raw-part editing and the previous detailed
  inventory have no equivalent public replacement. Same-format preservation and loss warnings are unchanged.
- `anchorTextFormula`, `sanitizedName`, `cleanMergedRange` and `asAssumedOutsideODF` remain public for model editing.

### Added

- `Workbook.preservationSummary`: a snapshot of the source format, opaque part count and VBA presence without
  expanding preserved parts. Counts exclude XML fragments and modelled objects.
- `Sheet.contentState` / `SheetContentState`: distinguish normal grids, worksheets excluded by selection, and
  non-grid sheets, independently of tab visibility. State follows renaming and moving; a duplicate gets its own
  preservation and is a plain grid. A chart sheet left out of the selection stays `.nonGrid`. Writing cells
  does not make an unread or non-grid source readable; existing loss warnings still apply.
- **`StreamingReader.tableNames(inSheet:)`** (Appendix B.50) answers what a sheet's tables are called, in the order
  `table:` counts through and in the same number `tableCount(inSheet:)` reports. A table the format does not name is
  `nil` — every table of an XLSX, ODS or CSV sheet, and a Numbers table whose document records no name; nothing is
  invented to fill the gap.
- `Codec` and the values each product publishes: `.xlsx` / `.xlsm` (SheetXLSX), `.ods` (SheetODS),
  `.numbers` (SheetNumbers), `.csv` (SheetCSV). A `Codec` exposes only `format` and cannot be constructed.
- An external-package check for the public preservation API and inaccessible internals, run on macOS and Linux CI.
- An external-package check for the save APIs — each of the five file writes and conversions must warn when
  its result is ignored, fail under warnings-as-errors, and accept an explicit use or discard — run on macOS
  and Linux CI.
- An external-package check for the codec API — four link configurations build and run, and the codec types,
  `Codec`'s initializer, the old `CodecSet` initializer and the names without replacements must not resolve —
  run on macOS and Linux CI.

## [0.19.1] — 2026-09-06

### Fixed

- **Numbers ignored every date format.** A date's format was written as a `CUSTOM_DATE` format struct, which
  Numbers only honours when a matching custom-format archive exists in the document — there was none, so a cell
  formatted `yyyy/m/d` showed as `01/09/2026 0:00`. The struct is now the built-in `DATE` kind with the same
  `date_time_format` pattern, which Numbers draws as written (`2026/9/1`). Reading is unchanged: both kinds were
  already mapped back to the Excel code. Measured in Numbers 2026-09-06 through Stream's export.

## [0.19.0] — 2026-09-06

### Added

- **WebAssembly (wasm32-wasi).** The library builds and runs under WASI with the swift.org toolchain and its
  Wasm SDK (`swift build --swift-sdk swift-6.3.3-RELEASE_wasm`; Xcode's Swift has no WebAssembly backend). WASI has
  no zlib, one thread, no temporary files and no resource bundles, so five places branch on `#if os(WASI)`
  (spec Appendix B.45): a pure Swift DEFLATE route — a complete RFC 1951 inflater for reading, stored blocks for
  writing (valid DEFLATE that folds nothing; files come out larger) — and a table CRC-32; ZIP64 markers and the
  default expansion limit made safe for a 32-bit `Int` (`16 << 30` is 0 there, which refused every file);
  the XLSX sheet read runs one sheet after another; `CodecSet.write(to:)` writes without the atomic replace; the
  Numbers codec's schema and template are read from `/SwiftSheets_SheetNumbers.resources/`, which the host
  mounts, instead of `Bundle.module`. The Apple, zlib and Linux routes are untouched, and the native suite is
  unchanged. Verified with node's WASI against Stream's golden fixtures (xlsx import byte-for-byte; xlsx / ods /
  numbers written and read back); LibreOffice opens all three. Not yet verified in Numbers or Excel themselves.

## [0.18.0] — 2026-09-05

### Added

- **`CodecSet` — the facade for whichever codecs an app links** (spec Appendix B.44). Every entry point the
  umbrella has — open a file with the format detected from its bytes, ask a file about itself before reading it,
  write, convert, read row by row, write row by row — is a method of a `CodecSet`, a table of codecs keyed by
  format, declared in `SheetCore`. An app that links `SheetXLSX`, `SheetODS` and `SheetNumbers` and not the
  umbrella (nor `SheetCSV`) makes its own set and has the same facade, the same detection and the same refusals:
  ```swift
  let codecs = CodecSet([XLSXCodec.self, XLSMCodec.self, ODSCodec.self, NumbersCodec.self])
  let summary = try codecs.inspect(contentsOf: url)
  let reader = try codecs.streamingReader(contentsOf: url)
  ```
  A file of a format the set lacks is refused by name — `unsupportedFeature("no codec for .csv is in this
  CodecSet — link the SheetCSV product, or the SwiftSheets product, which has every codec")` — never passed off as
  unrecognised. Until now these entry points lived only in the `SwiftSheets` product, so linking anything less
  than everything lost all of them, which is not what "import only what you need" promised. The `SwiftSheets`
  product is now `CodecSet.all` plus its old names: `Workbook(contentsOf:)`, `Workbook.inspect`, `write(to:as:)`,
  `Workbook.convert`, `StreamingReader(contentsOf:)` and `StreamingWriter(url:)` behave exactly as before.
- **`inspect` on every codec.** `XLSXCodec.inspect`, `XLSMCodec.inspect`, `ODSCodec.inspect`, `NumbersCodec.inspect`
  and `CSVCodec.inspect` answer what `Workbook.inspect` answers for their format, and are what a `CodecSet`
  dispatches to; so are the new `streamingReader(contentsOf:)` / `streamingReader(data:…)` /
  `streamingWriter(url:…)` and `read(contentsOf:)` / `inspect(contentsOf:)` on each codec (the folder form of a
  Numbers document is opened by the Numbers codec's own overrides).
- A test target that links the core and three codecs only, `PartialLinkTests`, proves the facade works without
  the umbrella imported and that the missing format is refused by name.

### Changed

- **`StreamingReader` and `StreamingWriter` are declared in `SheetCore`**, not in the `SwiftSheets` module. Code
  that imports `SwiftSheets` and writes `StreamingReader(contentsOf:)` is unchanged (the umbrella re-exports
  `SheetCore`); code that spelled the module out — `SwiftSheets.StreamingReader` — now writes
  `SheetCore.StreamingReader`.
- **`SpreadsheetCodec` has six more requirements** (`inspect`, the two `contentsOf:` forms, the two streaming
  readers, the streaming writer). Only the library's own codecs conform; a conformance outside it would need the
  new members (pre-1.0, as CONTRIBUTING says minor versions may).

## [0.17.2] — 2026-09-05

### Fixed

- **The row-by-row reader's peak no longer grows with the file** (spec Appendix B.39.8, Rev 4.31). The
  0.17.1 record showed it: at 100 columns, a million to ten million cells took the XLSX streaming reader from
  19 to 62 MB, ODS from 228 to 709 MB and Numbers from 53 to 329 MB, while every streaming writer stayed flat.
  Two causes, measured one process per stage:
  1. *The inflater's pieces were as large as 256 KiB of compressed bytes expanded to.* Six-fold for an XLSX sheet
     part; sixty-fold for an ODS content part, so every piece was 15 MB, and on macOS an allocation that size
     freed by the caller stays counted against the process. Each piece expanded added itself to the peak. One
     call now hands back at most 1 MiB (the size of a stored piece) and the rest of the read waits for the next
     call — for both decompression backends, and a part that expands a thousand-fold no longer makes a 256 MB
     piece either.
  2. *A file opened by URL was mapped, and the pages a walk touched stayed resident.* Touching a Numbers file
     alone cost its 282 MB. `StreamingReader(contentsOf:)` and the three format readers now read the file
     through positioned reads, the way `SheetFormat.probe(contentsOf:)` already did, and probe the format with
     the reader's own limits (for bytes as well: a package the default limits refuse opens when the caller's
     limits allow it — it used to be called unrecognised).
  A million cells: XLSX 19 → 13 MB, ODS 228 → 15 MB, Numbers 53 → 26 MB. Ten million: XLSX 62 → 19 MB,
  ODS 709 → 14 MB, Numbers 329 → 61 MB. ODS is flat across the two; what XLSX and Numbers still add between them is
  the shared-string table and the string list with its index — the strings a reader must hold, which the README
  has always named — not the file. Time is unchanged: the old and the new build, run alternately on the same
  machine at the same time, walk a million cells in the same seconds. The whole-model read fell as well, since it expands its parts the same way: about 40 MB less at a
  million cells in the same side-by-side runs (the record says 215 → 201 MB). The record's ten-million-cell *times* were taken on an 8 GB machine running other
  applications, with 6 GB of swap in use, and are not comparable with 0.17.1's (an untouched operation, the
  whole-model CSV read, went from 21.7 to 48.6 s); the streaming peaks are unaffected by that. The README's numbers and
  [the performance record](https://nanbu.github.io/SwiftSheets/performance.html) are re-measured.

### Changed

- **Performance is measured and checked on macOS only.** The Linux CI job judges behaviour, not numbers; a Linux
  measurement is taken only when asked for (AGENTS.md, spec Appendix B.39.11).

## [0.17.1] — 2026-09-05

### Changed

- **The measurement standard is 100 columns × 10,000 rows and × 100,000 rows** (spec Appendix B.39.11, Rev 4.30):
  a million cells — a data-heavy everyday file — and ten million — a large one. Round numbers that cover the two
  situations a reader thinks in. The README's nine numbers now come from the first tier; the ten-column
  million-cell record they came from since 0.12.0, and the 200-column three-tier grid of 0.16.1, both retire (their
  numbers stay in this changelog and in the appendix). One driver, `scripts/bench.sh` → `scripts/bench.py`, writes
  one record, the `tiers` of `docs/performance.json`, and the page shows both tiers in one table. Readers are
  measured on the whole-model writer's file — the file an application writes — and the streaming writer's file is
  read separately and labelled as such; nothing picks one silently. The memory and disk guards stay for machines
  smaller than the 8 GB both tiers fit. Nothing in the library changed — but the README's numbers did, and one
  of them says something the ten-column shape hid: the ODS row-by-row reader peaks at 228 MB on a hundred-column
  million-cell sheet, nearly the whole model's 233 MB (42 MB at ten columns). It is on the plan.

## [0.17.0] — 2026-09-05

### Changed — breaking

- **The plain products contain no encryption code; opening and protecting files moved to two new products**
  (spec Appendix B.39.9, Rev 4.29). Whichever of SwiftSheets, SheetCore, SheetXLSX, SheetODS, SheetCSV and
  SheetNumbers an app links, no cipher goes into its binary: a protected file is recognised and refused by name,
  and the refusal says which product opens it. `SheetDecrypt` opens protected files and contains nothing that
  encrypts; `SheetEncrypt` protects them and re-exports SheetDecrypt. The reason is what an app can declare about
  itself — "no encryption" or "decryption only" — and that follows from its `Package.swift` alone. The two products
  depend on the umbrella (their conveniences extend its facade); nothing depends on them.
  Removed and where each went:

  | Removed | Instead |
  |---|---|
  | `ReadOptions.password` | `Workbook(contentsOf:password:options:)`, `Workbook.read(_:password:…)` in SheetDecrypt |
  | `InspectOptions.password` | `Workbook.inspect(contentsOf:password:options:)`, `Workbook.inspect(_:password:…)` in SheetDecrypt |
  | `WriteOptions.password` | `wb.write(to:as:options:password:)`, `wb.write(as:options:password:)`, `wb.data(as:options:password:)` in SheetEncrypt |
  | `StreamingReader(contentsOf:limits:password:csv:)` / `(data:…password:…)` | `StreamingReader(contentsOf:password:limits:csv:)` / `(data:password:…)` in SheetDecrypt |
  | `XLSXStreamingReader(data:limits:password:)` / `(contentsOf:…)` | Decrypt first: `XLSXStreamingReader(data: try decrypt(data, password: …))` |
  | `ODSStreamingReader(data:limits:password:)` / `(contentsOf:…)` | Decrypt first: `ODSStreamingReader(data: try decrypt(data, password: …))` |

  The pure functions underneath are `SheetDecrypt.decrypt(_:password:)` (OOXML or ODF told apart from the bytes;
  the plain package comes back, and data that is not protected comes back as it is) and
  `SheetEncrypt.encrypt(_:as:password:)`. `SheetError.wrongPassword` stays in the core. Nothing about the
  arithmetic changed — the standards' vectors pass unchanged — and nothing about the plain paths' speed or memory.

### Added

- `scripts/check-no-crypto.sh`, run by CI on macOS and Linux: builds three small executables (the plain products;
  plus SheetDecrypt; plus SheetEncrypt) and reads their symbol tables, after first confirming that the full one
  *does* carry the encrypting symbols — so a broken pattern fails rather than passing empty. The same is checked at
  the object level, where an executable's table cannot mislead.
- Test targets `SheetDecryptTests` (links SheetDecrypt only: the fixtures other encryptors made open, and nothing
  else) and `SheetEncryptTests` (round trips, the AES vectors, the compound file, the parity judges).

### Fixed

- **A protected XLSX over a megabyte was refused as a legacy `.xls`.** The probe looked for the `EncryptedPackage`
  stream name in the first mebibyte of a compound file, but the directory that holds the names follows the streams
  — Office and this library both write it after the package — so every protected file bigger than that looked like
  an old `.xls` (to `ReadOptions.password` too, since 0.12.0). Found by protecting the 200-column million-cell
  workbook (4.5 MB) while measuring this release. The detection is the same (the signature, then the name as
  UTF-16LE); the scan now runs to the end of the file, a window at a time, in `SheetFormat.probe(contentsOf:)` as
  well.

## [0.16.1] — 2026-09-05

### Added

- **The 200-column standard** (spec Appendix B.39.11). `scripts/bench.sh --grid` measures the same operations as
  the million-cell record with the width fixed at 200 columns and the rows at 5,000 / 50,000 / 500,000 — a
  million, ten million and a hundred million cells — into the `grid` of `docs/performance.json` and a second
  table on the performance page. A whole-model operation is measured only when its projected peak fits in 60%
  of physical memory, and a write only when the free disk is 1.5× the room it needs; anything else is recorded
  as skipped with the reason, never as a blank. The bench takes its width from `SWIFTSHEETS_BENCH_COLUMNS` and
  gains a streaming CSV write.
  On the 8 GB machine the record was made on, the hundred-million-cell tier could be measured only row by
  row — written and read back: XLSX 191 s / 10 MB and 193 s / 452 MB, ODS 360 s / 17 MB and 424 s / 951 MB, Numbers 340 s / 228 MB and 82 s / 1197 MB, CSV 87 s / 7 MB and 133 s / 10 MB — and the
  row-by-row reads' peaks grow with the rows, which is the next thing to look at.

### Fixed

- **A streamed XLSX or ODS was refused as "not valid UTF-8" when a multi-byte character straddled a piece
  boundary.** The row-by-row reader checks the bytes as they arrive and, after each piece, resumed the check a
  fixed three bytes from the end of what it held — which can be the continuation byte of a character that is
  complete, and a continuation byte is not valid UTF-8 on its own. Found by the 200-column bench on a streamed
  ten-million-cell sheet with 分類A in every row; the check now resumes exactly where the previous one stopped.

## [0.16.0] — 2026-09-05

### Added

- **Pictures written into ODS** (spec Appendix B.43). `addImage(_:at:sizing:)` and `addImage(_:over:)` — the
  same calls that place a picture in an XLSX — now write it into an ODS document: one part under `Pictures/`
  per picture, named in the manifest with its media type, and a `draw:frame` in the anchor cell sized in
  centimetres from the pixel size (96 dpi). A picture over a range names the cell past its far corner as its
  end, which LibreOffice reads as an anchor that resizes with its cells and stretches the picture over the
  range. The ODS writer no longer reports pictures as dropped; the pictures of a source ODS are still carried
  unlinked, as before. Reading is unchanged: the ODS reader skips `draw:frame`, so a picture written this way
  does not come back through it — the feature matrix says so.

## [0.15.0] — 2026-09-05

### Added

- **One streaming writer for every format** (spec Appendix B.42). `StreamingWriter(url:)` in the `SwiftSheets`
  module takes the format from the path's extension, as `Workbook.write(to:)` does, or from `format:`, and
  writes rows as they arrive whether the file is XLSX / XLSM, ODS, Numbers or delimited text; `addSheet(named:)`,
  `append(_:)` and `close()` are the same for all of them, and `warnings` says what the format could not carry.
  Behind it stand `XLSXStreamingWriter`, the new `ODSStreamingWriter` and `NumbersStreamingWriter`, and
  `CSVStreamingWriter`, each usable on its own.
- **ODS row by row.** An ODS document is one part whose styles come before its tables, so the rows are turned
  into XML as they arrive (registering the styles they wear) and set aside — in memory while small, on disk once
  not — and `close()` writes the head, the styles and then each sheet's rows a piece at a time. Memory stays a
  few megabytes whatever the row count; the disk holds the rows once until the end. Over a million cells:
  4.2 s and 22 MB.
- **Numbers row by row.** A tile of 256 rows is packed and written into the file the moment it fills and let
  go; what waits for the end is the table model, the string list (one entry per distinct text), the style list
  and a row header of about a dozen bytes per row. A formula is written as its cached value, rich text as plain
  text, and links, notes and cell controls are dropped — each counted in `warnings`. A tile's rows are written
  at one width, so the table is as wide as its widest row and a row wider than the tiles already written is
  refused: give the first row every column the table will need. Over a million cells: 10.3 s and
  60 MB.
- `XLSXStreamingWriter` writes a macro-enabled package (`.xlsm`, with no macros in it) on request, which is what
  the umbrella does for an `.xlsm` path.

### Changed

- **`SheetXLSX.StreamingWriter` is `XLSXStreamingWriter`**, the pair of `XLSXStreamingReader`. Anyone importing
  `SwiftSheets` keeps writing `StreamingWriter(url:sheetName:)` — the umbrella writer of that name takes the
  same arguments and writes XLSX for an `.xlsx` path — and gains the other formats; anyone importing `SheetXLSX`
  alone renames.

### Fixed

- **The rows an ODS write sets aside on disk are read back with `read(2)`.** `TextSpill` read them back through
  `FileHandle`, which on Darwin keeps what it has read resident: the streaming ODS write's peak grew with the
  row count (42 MB at 20,000 rows, 123 MB at 100,000) although the rows were on disk. One reused buffer and
  `read(2)` bring it to 23 MB whatever the row count, and the whole-workbook ODS write, which spills the same
  way, drops by 30 MB.

## [0.14.0] — 2026-09-05

### Added

- **Sheets read side by side** (spec Appendix B.41). An XLSX / XLSM workbook's sheets are parsed at the same
  time once the shared strings and the style table are in — the model, the warnings and the first error come
  out in sheet order exactly as before. It happens on its own when there are at least two sheets and their
  parts expand to 4 MiB or more between them, a size the ZIP directory already states; `ReadOptions.concurrency`
  caps it (`1` reads one sheet at a time, `n` at most `n` at once, and does so even for a small workbook). The
  number is also the handle on memory: what reading side by side adds is the working room of the sheets in
  flight, never more than that many. Over a million cells in eight sheets: 2.7 s and
  145 MB one at a time, 1.2 s and 257 MB side by side; a one-sheet workbook
  reads as it did. ODS and Numbers ignore the option (one part; read from an index).

### Changed

- The performance record was taken again at the parallel-read commit; the README's Limits row quotes it. The
  ODS row-by-row read's peak moves between about 40 and 70 MB from one run to the next (the same code, the
  same file — when the expanded pieces are let go is not deterministic), and the record quotes the run it made.

### Fixed

- **A part naming an encoding nobody decodes is refused before the parser sees it.** The UTF-8 check that
  keeps Foundation's libxml2-backed parser from trapping on an element name (spec Appendix B.38) let through
  any part whose declaration named another encoding, on the grounds that the parser decodes those itself. It
  does when it knows the name; a name it does not know — a fuzzed declaration — it reports and carries on
  with the bytes as they are, and the same trap took the Linux CI down. The exemption is now the list of
  8-bit encodings libxml2 decodes; any other name is `malformedPart`, and a declared UTF-16 on 8-bit bytes is
  checked as UTF-8, which is how the parser reads it. The fuzz suite can leave the mutant it is reading on
  disk (`SWIFTSHEETS_FUZZ_KEEP_DIR`), so the next trap hands back its cause.
- **The Snappy decoder keeps its state in plain locals and caps a block's declared length at 256 MiB.** It was
  rewritten for the trap above before the crashed thread had been read — the decoder was not the cause — and
  the rewrite stays: every index is checked before use, and the decoder is fuzzed on its own
  (`SnappyFuzzTests`) apart from any document.

## [0.13.0] — 2026-09-05

### Added

- **One streaming reader for every format** (spec Appendix B.40). `StreamingReader(contentsOf:)` in the
  `SwiftSheets` module detects the format the way `Workbook(contentsOf:)` does and walks the file row by row
  whether it is XLSX / XLSM, ODS, Numbers or delimited text; `forEachRow(inSheet:)`, `rows(inSheet:)` and
  `forEachRow(inSheet:valuesOnly:)` read the same for all of them, and the rows come back as the same
  `StreamedRow`. Behind it stand `XLSXStreamingReader`, the new `ODSStreamingReader` and `NumbersStreamingReader`,
  and `CSVStreamingReader`, each usable on its own. A Numbers sheet's second and later tables are reached with
  `table:` (0 is the first, the one `Sheet.table` is), and `tableCount(inSheet:)` says how many there are; for
  any other format a table other than 0 is an error rather than an empty walk.
- **ODS row by row.** The body is expanded a piece at a time and the table asked for is walked as it goes by;
  the tables before it are skipped as subtrees and the ones after it are never read. A row the file writes once
  with `number-rows-repeated` is delivered that many times, as the whole-workbook reader expands it, and runs of
  empty rows past the padding threshold are not. The cell-text rules of ODF (paragraphs, runs, white space,
  links, notes) now live in one place, `ODSCellText`, that both readers share. Over a million cells: 4.3 s and
  42 MB, against 4.0 s and 233 MB for the whole model.
- **Numbers row by row, from an index rather than a decoded tree.** `NumbersObjectIndex` reads every part's
  archive headers once, decodes objects on demand, and lets go of the parts that hold nothing but tiles (the
  256-row blocks a table's cells live in), expanding each again only when a walk reaches it. Over a million
  cells: 1.6 s and 85 MB, against 2.6 s and 323 MB for the whole model.
- **ODS carries the workbook structure lock** (spec Appendix B.40.4): `wb.protection.lockStructure` is written as
  `office:spreadsheet table:structure-protected="true"` (ODF 1.3 §9.1.2) and read back; LibreOffice keeps it
  when it re-saves the file. The key is not carried — ODF's is a digest of another kind than Excel's — and the
  window lock, the revision lock and the passwords, which ODF has no spelling for, are still reported. The
  feature matrix had this row as "no concept in ODF", which was wrong.
- **XLSX carries iteration and full precision** (spec Appendix B.40.4): `<calcPr iterate iterateCount
  iterateDelta fullPrecision>` is read into `CalculationSettings` and written from it, so a workbook that
  iterates its circular references keeps doing so across a save, and one converted from ODS keeps the setting
  instead of a warning that wrongly called it OpenDocument-only. The rest of `<calcPr>` (`calcMode`, `refMode`,
  …) travels through a same-format save in `PreservationStore.calcPrAttributes`.
- **A million-cell Numbers document is on the performance record** for the first time: writing 8.0 s and
  413 MB, reading 2.6 s and 323 MB, row by row 1.6 s and 85 MB.

### Changed

- **`SheetXLSX.StreamingReader` is `XLSXStreamingReader`.** Anyone importing `SwiftSheets` keeps writing
  `StreamingReader(contentsOf:)` and gains the other formats; anyone importing `SheetXLSX` alone renames. No
  alias is kept, since one would make the name ambiguous under the umbrella import. `StreamedRow`,
  `StreamedCell` and `StreamingReadOptions` moved to `SheetCore`.
- **Numbers reads twice as fast.** Half the time of a million-cell read went into turning each cell's
  decimal128 into a `Decimal` by fourteen multiplications and a round trip through text; a significand that fits
  in 64 bits (nearly every number a spreadsheet holds) now goes straight in, and whether it is a whole number is
  decided on the integers. The general road stays for wider significands, and a test holds the two to the same
  answer at the edges. Over a million cells, reading 5.9 → 2.6 s; over a hundred thousand, 0.58 → 0.29 s.
- The feature matrix says ZIP64 is read and written (it has been since 0.12.0; the row still said "none") and
  has a row-by-row-reading row for ODS and Numbers as well as XLSX.

## [0.12.0] — 2026-09-05

### Added

- **ZIP64** (spec Appendix B.39.1). Packages with a part past 4 GB, or more than 65,535 parts, are read and
  written; the ZIP64 records are written only when a package needs them. The container reader takes its bytes
  from a source that can be a buffer, a mapped file, or a file read in pieces with positioned reads, and never
  asks for the whole file. An entry can be expanded a piece at a time (`ZipEntryStream`), and copied into
  another package still compressed, without expanding it.
- **Limits on what a package may declare about itself** (`ZipLimits`, `ReadOptions.limits`): at most 100,000
  parts, 16 GiB expanded in total, a thousandfold expansion for any part over 16 MiB, no two parts sharing bytes,
  and expansion that stops at exactly the size an entry declares — the shapes a decompression bomb takes. A
  package past any of them is `corruptedContainer`; the limits can be raised for a package you know.

- **Ask before reading** (spec Appendix B.39.3). `Workbook.inspect(contentsOf:)` answers with the sheets a
  file declares, how many cells each says it holds, what the package expands to and who wrote it — without
  making a single cell. XLSX reads the head of each sheet part for its `<dimension>`; ODS walks its content
  once as bytes and multiplies the run-length counts instead of expanding them; Numbers reads each table's
  own row and column counts. `InspectOptions(countCells: true)` walks the markup and counts what is really
  there. This is how a reader of untrusted files chooses a `ReadOptions.cellLimit`.

- **The bench is public** (spec Appendix B.39.11). `Benchmarks/` is a package that measures the checkout it
  sits in; `scripts/bench.sh` runs each measurement in its own process from a fresh release build and writes
  `docs/performance.json` with the machine, toolchain and commit; `scripts/build-performance-page.py` turns it
  into [the performance record](https://nanbu.github.io/SwiftSheets/performance.html), and its `--check` runs in
  CI so the README's numbers cannot drift from what was measured. Over a million synthetic cells at this
  release: reading 2.8 s and 221 MB (was 5.7 s and 256 MB), streaming reads 1.9 s and 23 MB (was 5.1 s and
  61 MB), writing 1.7 s and 258 MB (was 2.0 s and 360 MB), ODS reads 3.9 s (was 13.0 s), ODS writes 313 MB
  (was 641 MB).
- **Read only the sheets you ask for** (spec Appendix B.39.10). `ReadOptions(sheets: .named([…]))` or
  `.indices([…])` parses those sheets and no other. An XLSX sheet left out is carried as the bytes it arrived
  in and written back unchanged — the writer keeps the shared-string table and the cell formats at their
  original indices so the untouched sheet still finds them — and reported as `degraded`; an ODS or Numbers
  sheet left out comes back empty, and writing such a workbook reports it as `dropped`.
- **Delimited text one record at a time**: `CSVStreamingReader` (`forEachRow`, or `for try await row in
  reader.rows()`) decodes and parses the file in 256 KiB pieces; `CSVStreamingWriter` puts each record straight
  into the file.
- **Rows as a sequence**: `for try await row in reader.rows(inSheet:)` on `StreamingReader` pulls the sheet one
  piece at a time as the loop asks, and stops reading when the loop does. `forEachRow` stays.
- **Password-protected files are read and written** (spec Appendix B.39.9). `ReadOptions.password` opens an
  Excel workbook protected the way Excel 2010 and later do it (ECMA-376 agile encryption: AES in CBC mode under
  a key derived by SHA-1 / SHA-256 / SHA-512, the package integrity checked by HMAC) and an OpenDocument
  package encrypted as ODF 1.2 / 1.3 say (AES-CBC per entry, PBKDF2 from a SHA-1 / SHA-256 start key);
  `WriteOptions.password` writes the same forms with what Excel and LibreOffice themselves use (AES-256 and
  SHA-512 over 100,000 rounds; AES-256 with PBKDF2 over 1,024 rounds per entry). A wrong password is
  `SheetError.wrongPassword`; the older forms — Excel 2007's "standard" encryption, RC4, ODF 1.1's Blowfish, a
  password-protected Numbers document — are named and refused. The arithmetic (AES, SHA-1, SHA-256, SHA-512,
  HMAC, PBKDF2, the OLE compound file) is written out in `SheetCore`, checked against the standards' own
  vectors, and judged from outside: msoffcrypto-tool decrypts what this library protects, and an independent
  ODF decryptor built on the `cryptography` library does the same for ODS.
- **Detection without reading the file** (spec Appendix B.39.4). `SheetFormat.detect(contentsOf:)` reads the
  first four bytes, the ZIP directory at the end of the file and one small entry — under 16 KiB for a workbook
  of any size, and never the file itself. `SheetFormat.probe` answers in one call: a spreadsheet of some
  format, a file the library recognises but will not open (encrypted OOXML, ODF or Numbers, or a legacy
  `.xls`) and why, or nothing it knows. A Numbers document saved as a folder (a package with `Index.zip`) is
  detected, read and inspected; it used to fail with "is a directory". Text is judged as bytes now, without
  decoding a window into a string first.

### Changed

- **No cell ceiling by default** (spec Appendix B.39.2). `ReadOptions.cellLimit` used to stop a read at a
  million cells; it now defaults to no limit, and is there to be set by a reader of untrusted input. How many
  cells are worth holding is the caller's decision.
- **Parts a reader does not interpret travel folded** (spec Appendix B.39.7). A chart, an image, a pivot cache,
  a VBA project is kept as the compressed bytes the package held, and a same-format write copies them as they
  lie: never expanded, never folded again, byte for byte in the literal sense. `PreservationStore.opaqueParts`
  expands them only when read; `opaquePartNames` and `opaquePartCount` answer without expanding.
- **The readers no longer hold a part either** (spec Appendix B.39.8). A sheet part, the shared-string table
  and an ODS body are expanded 256 KiB at a time and scanned as they arrive; what straddles a piece boundary
  is carried to the next piece and nothing else is kept. Over a million cells the streaming reader peaks at
  23 MB instead of 61 (the shared strings are most of it), the ordinary read at 221 MB instead of 254 (the
  model itself is 203), an ODS read at 233 MB instead of 318. A test holds the reader to a couple of pieces.
- **The writers no longer hold a sheet's XML.** Rows go to the compressor 64 KiB at a time; the ODS body, which
  has to exist before the styles it registers can be written, is kept in pieces and spilled to a temporary file
  past 8 MiB. Over a million cells: writing peaks at 258 MB instead of 360 (the model itself is 203), ODS
  writing at 313 MB instead of 641, and opening a workbook with charts, editing one cell and saving it takes
  3.8 s and 288 MB instead of 6.9 s and 397 MB.
- **The XML inside a package is read by a byte-level scanner of the library's own** (spec Appendix B.39.6),
  not by Foundation's parser: names are compared as bytes, strings are made straight from UTF-8, and a
  preserved subtree is the source bytes themselves rather than a re-serialisation. Every reader keeps its
  contract — the same three events, from the same handler protocol — and every XML part of the fixture corpus
  yields an identical event stream from both engines. Parts in UTF-16 or another declared encoding still go to
  Foundation, and `-DSWIFTSHEETS_FOUNDATION_XML` puts everything back on it; CI runs the suite that way too.
  Over a million cells, back to back on the same machine: reading 5.5 → 2.6 s, streaming reads 4.6 → 1.8 s,
  ODS reads 13.9 → 3.7 s.
- **Faster without changing a byte of any file** (spec Appendix B.39.5): whether a number under a format is
  a date is decided once per format rather than once per cell; a cell's style index is looked up by the
  shared style object it points at rather than by hashing the style; the streaming writer hands rows to the
  compressor 64 KiB at a time; ODS paragraphs and Numbers' Snappy blocks skip the copies they used to make.
  Over a million cells, measured back to back on the same machine: reading 5.6 → 4.2 s, streaming reads
  5.1 → 3.2 s, writing 2.0 → 1.7 s.
- CRC-32 is computed by zlib (0.001 s over a 33 MB part where the Swift loop took 0.09 s), and the one-shot
  compressor no longer copies its output to trim it.

## [0.11.2] — 2026-09-04

### Changed

- **Nothing Apple-only is left in the library** (spec Appendix B.38). DEFLATE — ZIP's method 8 — now goes through
  one seam, `Deflate`, with two implementations behind it: Apple's Compression framework where it exists, and the
  system zlib otherwise (`Sources/CZlib` is a module map over the `zlib.h` that is already on the machine; SwiftPM
  resolves nothing new). SHA-512, which sheet protection needs, is written out in `SheetCore` rather than taken from
  CryptoKit — Excel's default hundred thousand iterations cost 0.29 s in a release build, and the digests are checked
  against FIPS 180-4's published vectors and against CryptoKit itself. `XMLParser` is imported from `FoundationXML`
  where Foundation is split. The ZIP container code itself is unchanged.
- **Linux is supported.** CI runs the whole suite on it — 944 tests, nothing excluded — as well as twice on macOS,
  once over each DEFLATE. Getting there took the Linux job three verdicts: two expressions its type checker would not
  solve, and then a crash that was not ours to make but was ours to avoid (below). visionOS stays unclaimed: nothing
  blocks it, but nobody runs the suite on it.

### Fixed

- **XML whose bytes are not valid UTF-8 is reported as a malformed part, instead of costing the caller their process**
  (spec Appendix B.38). Where Foundation's XML parser is the one built on libxml2, an element name carrying such bytes
  does not come back as a parse error — the process traps inside the parser while that name is turned into a `String`.
  Parts are now checked before the parser sees them, and the error names the byte. A part that says it is something
  else — by a byte-order mark, or by naming an encoding in its declaration — goes through untouched. The specimen a
  fuzz campaign found is kept as a fixture. Reported upstream as
  [swiftlang/swift-corelibs-foundation#5536](https://github.com/swiftlang/swift-corelibs-foundation/pull/5536); the
  check stays regardless, since a machine with an older Swift keeps the fault.

## [0.11.1] — 2026-08-31

### Fixed

- `scripts/make-verification-samples.sh` fetches openpyxl through **uv** when the Python on PATH lacks it, instead
  of requiring a virtual environment belonging to another project. The release checklist's sample workbook could
  not be built on this machine, and that is how the defect below went unnoticed.

### Fixed

- **A cell style on any sheet after the first no longer produces a `.numbers` document Numbers.app refuses to
  open** (spec Appendix B.37). Numbers follows a reference into another component through the package metadata,
  so a crossing the metadata does not declare is one it cannot follow — and it refuses the document without
  saying why. The styles a copied sheet's table names live in the stylesheet component, and their crossings were
  never recorded: a copied sheet's own component is only *queued* while that sheet is written
  (`flushComponents` runs once, at the end, because re-walking the metadata per object turned a one-second write
  into a two-minute one), so `componentID(forObject:)` answered nil and the registration was skipped altogether.
  The first sheet is patched into the template, whose component already exists — which is exactly why a style on
  sheet 1 was fine and the same style on sheet 2 was not. Crossings are now collected while the sheets are
  written and registered once every component exists, and one that still has nowhere to go is reported instead
  of dropped.
  Found by running MAINTENANCE.md's release checklist end to end for the first time, which became possible in
  this release because the sample script now fetches openpyxl through uv. Every other reader — numbers-parser,
  LibreOffice, our own — read the broken document happily; only Numbers objected, which is why nineteen probes
  and four judges had not caught it. `19-style-on-second-sheet` is the probe that would have, and
  `NumbersCrossingTests` pins the invariant without needing Numbers.app, so CI catches a repeat.

## [0.11.0] — 2026-08-31

### Fixed

- **A Numbers form is no longer dropped in silence** (spec Appendix B.36). A form is Numbers' data-entry view —
  built on an iPhone or an iPad, sitting in the tab bar beside the sheets, and filling in a table that already
  exists somewhere else. The reader kept only the tabs whose archive was a plain sheet and passed over everything
  else without a word, so a two-tab document came back as one sheet and no warning. The form is still not turned
  into a sheet — it holds no values of its own, and an empty sheet in the model is a lie the writer would copy —
  but it is now reported, naming **the form and the table typing into it fills in**, so a reader knows both what
  went and what did not. A tab of any other kind is named by its archive type on the same path.
  The fixture (`Fixtures/numbers/form-15.numbers`) is the maintainer's own, made on an iPhone: a form cannot be
  made on a Mac, and this project does not invent specimens.
  **The feature matrix now has no `unverified` rows** — all 191 are backed by a measurement or by the code.


- **The published documents no longer keep their numbers by remembering** — three had already drifted.
  `docs/format-support.html` and `docs/interoperability.html` still named SwiftSheets **0.7.2** in their titles,
  three releases behind; `docs/index.html` said the format support table covers 47 features when it covers 48;
  and the format support page said the kitchen-sink workbook returns **6** warnings for Excel and **9** for ODS
  when the measurement says 7 and 10. All four are corrected, and none of them can drift again:
  `APIContractTests.everyPublishedDocumentNamesTheCurrentVersion` checks the version in every `docs/*.html`
  title, and `FormatSupportTests.thePublishedTableSaysWhatTheMeasurementSays` reads the published table itself —
  every ○ and every × in its 44 rows must agree with what the 48-feature measurement found, along with the three
  scores and the three warning counts. △ ("goes through in another shape") is left to the page, since a binary
  probe cannot adjudicate it. Both checks were confirmed to go red when a mark or a version is edited by hand.


- **A chart sheet is no longer turned into a worksheet, silently** (spec Appendix B.35). SpreadsheetML lets a
  workbook carry a chart sheet — a chart that owns a whole tab — beside its worksheets. The reader parsed every
  sheet the workbook declared as a worksheet, so a chart sheet arrived as a sheet with no cells and **no
  warning**; writing the workbook back then put a `<worksheet>` root into the chart sheet's part, changed its
  content type to worksheet and changed the workbook relationship to `/worksheet`, while the part path still said
  `chartsheets/`. A package that contradicted itself, produced without a word. LibreOffice opened it and drew
  three pages where Excel's original drew two.
  `SheetPreservation.foreignSheet` (`ForeignSheet`) now carries such a sheet as it arrived — the part byte for
  byte, with the content type and relationship type the package gave it — and reading one is reported
  (`degraded`), because "no cells" without a warning reads as "the sheet was empty" rather than "this sheet is
  not a grid". Cells written into one are reported as dropped, since the part is written back unchanged. Dialog
  sheets and macro sheets take the same path. The fixture is Microsoft Excel's own work, built over AppleScript
  by `Tests/FixtureGenerator/make_chartsheet_fixture.py`, and LibreOffice is the judge: it now draws the same
  number of pages for what we wrote as for Excel's original.
  Found while filling in a row the new spec feature matrix had deliberately left marked `unverified`.

### Added

- **A feature matrix read from the specifications** —
  [docs/spec-feature-matrix.html](https://nanbu.github.io/SwiftSheets/spec-feature-matrix.html), and the same
  content as [YAML](https://nanbu.github.io/SwiftSheets/spec-feature-matrix.yaml). The existing format support
  table starts from the model's 48 features and measures what each format keeps; this one starts from what
  each format's own specification names — 191 rows, Excel 78 / ODS 56 / Numbers 57 — and says how far the
  library carries each, with the API for it. Read and write are separate columns, because a single one would
  be untrue: Numbers array formulas are read but not written, and a Numbers filter reads back as hidden rows
  with its rules dropped. Six statuses rather than two, because "unsupported" hides a real difference —
  `preserved` (the model has no word for it, but a same-format save returns it byte for byte, and a conversion
  drops it with a warning) is not the same thing as `none`. Two rows are marked `unverified` rather than
  guessed at: Excel chart sheets and Numbers form sheets, neither of which has a specimen to measure.
  Both documents are generated from `scripts/spec-feature-matrix.json` by
  `scripts/build-spec-feature-matrix.py`; CI runs it with `--check`, which also fails when the row count named
  in README.md or docs/index.html no longer matches the source. Numbers, again, are checked rather than
  remembered.

### Changed

- **Excel itself now judges sheet protection** (spec Appendix B.31). The modern SHA-512 password shipped in
  0.9.0 was verified against an independent Python implementation; it has now been verified against the
  application that has to accept it. `Tests/ExcelParity/verify_with_excel_app.py` drives Microsoft Excel
  (16.112.2) over AppleScript and reads each document's state: protected on open, **still protected after a
  wrong password**, unlocked after the right one. Three probes pass — an ASCII password, a Japanese one (the
  UTF-16LE path) and one on the workbook's structure — each carrying the modern hash alone, so no pass can be
  credited to the legacy sixteen-bit hash. No library code changed; this is the measurement the appendix was
  waiting for.

## [0.10.0] — 2026-08-28

### Added

- **Charts can be built now** (spec Appendix B.34, the fourth and final step of the MIT-adoption plan): column,
  bar, line and pie — the four kinds that carry most real work. `Chart(.column, title:)`,
  `chart.addSeries(values:categories:name:)`, `sheet.addChart(_:over:)`. Series ranges may skip the sheet name;
  the writer qualifies them with the host sheet and makes them absolute, since chart references accept nothing
  less. A chart rides the same drawing part as pictures: a sheet whose source file already carries a drawing gets
  the graphic-frame anchor spliced in after the preserved bytes, and chart parts, relationship ids and shape ids
  are numbered after the existing maxima. A chart with no series is not invented — counted and reported. ODS,
  Numbers and CSV count the charts they cannot hold. The XML structure was learned from libxlsxwriter's chart.c
  (BSD-2, consulted; no code copied — see NOTICE). Judged by openpyxl (all four kinds read back with their types,
  titles, series names and qualified references — the line chart with both series) and LibreOffice (all four
  render in the converted PDF: rising bars, horizontal bars, two crossing lines, six slices). Confirmed in
  real Excel by the maintainer (2026-08-28, read-only licence): the written workbook opens cleanly.

## [0.9.0] — 2026-08-28

### Added

- **Columns can size themselves to their content now** (spec Appendix B.33, the third step of the MIT-adoption
  plan). `autofitColumns(maxWidth:)` / `autofitColumn(_:maxWidth:)` measure every cell the way Excel draws it —
  text through XlsxWriter's per-character pixel table for Calibri 11 (BSD-2, translated — see NOTICE), numbers
  seven pixels a digit, TRUE 31 px and FALSE 36, formulas by their cached value — add the 7 px padding and the
  16 px filter button where one sits, and write the column width, capped at Excel's 255 characters. A column the
  caller already made wider only ever grows. One departure from the source, documented: East Asian wide
  characters measure 16 px, not the source's blanket 8, so Japanese text is not folded in half. An approximation
  by nature — the true width depends on the default font — and says so in its documentation.

- **Pictures can be placed on a sheet now** (spec Appendix B.32, the second step of the MIT-adoption plan).
  `SheetImage(data:)` reads the format (PNG, JPEG, GIF) and pixel size from the bytes; `addImage(_:at:sizing:)`
  pins one to a cell (`.original`, `.scaled`, `.fitCell`, or XLKit's `.resizeCellToFit`, which shapes the column
  and row to the image at the moment of the call) and `addImage(_:over:)` stretches one across a range. A sheet
  with no drawing part gets a freshly generated one; a sheet whose source file already carries a drawing — a
  chart, older pictures — gets the new anchors spliced into the preserved bytes, everything already there staying
  byte for byte, relationship ids numbered after the existing maximum. ODS, Numbers and CSV report the pictures
  they cannot hold, counted, never silently. Judged by openpyxl (both anchors read back at the right cells and
  sizes, the neighbouring chart intact) and LibreOffice. Adapted from XLKit and XlsxReaderWriter (both MIT — see
  NOTICE).

- **The modern sheet-protection password can be generated now** (spec Appendix B.31, the first step of the
  MIT-adoption plan). `setModernPassword(_:spinCount:salt:)` on `SheetProtection`, `WorkbookProtection` and
  `ProtectedRange` computes the iterated SHA-512 hash Excel 2010+ verifies (ECMA-376 §18.2.29: 16 random salt
  bytes, UTF-16LE, spin count 100,000 by default, the 0-based iteration counter appended little-endian each
  round), and `modernPasswordMatches(_:)` checks a password against whatever the file carries. The scheme itself
  is public as `ModernPasswordHash`, next to `LegacyPasswordHash`. Adapted from XLKit (MIT — see NOTICE);
  verified against an independent Python-hashlib implementation with pinned vectors, including a non-ASCII
  password. SHA-512 comes from CryptoKit, so SheetCore's framework list grows by one Apple framework and the
  package still has zero SwiftPM dependencies. `setPassword(_:)` keeps its legacy meaning untouched.

## [0.8.0] — 2026-08-28

### Added

- **A sheet can be edited in one scope now** (spec Appendix B.30, a maintainer proposal reviewed and adopted):
  `wb.editSheet(named:_:)` / `editSheet(at:_:)` hand the sheet to a closure and the changes are in the workbook
  the moment it returns — no copy to put back, so no edit is lost to a forgotten write-back. The edit is a
  transaction: a closure that throws leaves the workbook exactly as it was, which a reference-type model cannot
  offer without a hand-written deep copy. A name the workbook does not have throws the new
  `SheetError.sheetNotFound(name:)` rather than editing nothing in silence — the model layer's first throwing
  API, and a deliberate line: lookups (`wb.sheets["X"]`) stay Optional, an operation that cannot be performed is
  loud (pre-1.0 note: an exhaustive `switch` over `SheetError` gains a case). A rename inside the closure keeps
  the usual rules — validation, de-duplication, formulas follow. The single-statement path
  (`wb.sheets["Sales"]?["A1"] = 1`) keeps its copy-free in-place behaviour. The proposal's second stage, a
  `~Copyable` edit-session type, was declined: a session outliving its scope can commit stale edits over a
  restructured workbook, and the closure form rules that out at compile time.

- **The last three silent readers have voices now** (spec Appendix B.29, from three documents the maintainer built
  in Numbers' own UI — AppleScript has no vocabulary for any of them). A **Numbers filter** keeps its effect and
  names its loss: the rows it hides come back as hidden rows — measured row-for-row identical to Numbers' own
  Excel export, which also drops the rules — and the dropped rules are counted out loud. A **category grouping**
  comes back as the flat rows plus a warning naming the grouped columns (Numbers' own export bakes the grouped
  look into extra label rows and a shifted grid — a change of data this library does not copy). A
  **stock-quote cell** turns out to be a plain `STOCK` formula in current Numbers, already carried since the
  quote-function work; the quote-table variant's attribute pop-up menus are dropped out loud as on any second
  table. The **switched-off states** were measured too, on two more hand-made documents: turning a filter off empties
  the hidden-state list and keeps the rules in their off state; turning categories off flips `is_enabled` alone,
  the grouped columns and the tree staying whole. Neither retained set-up has a place in the model, so both are
  dropped out loud — and Numbers' own Excel export drops both without a trace. A **sort order** (a fifth hand-made document; the
  Sort panel has no on/off switch) reads the same way: applying a sort reorders the stored rows themselves, so
  the data comes back already sorted, and the remembered rules are dropped out loud, named by their columns —
  Numbers' own Excel export writes no sortState either. The corpus gains `category-15.numbers`,
  `category-off-15.numbers`, `filter-15.numbers`, `filter-off-15.numbers`, `sort-15.numbers` and
  `stockcell-15.numbers`.

- **A Numbers pivot now takes several fields on either axis** (spec Appendix B.28): two row fields, two column
  fields, three-deep nesting, mixed shapes — written as the real thing, with each group's own subtotal lane after
  its members and a grand-total lane last, one group-by per column-field prefix, and node UUIDs shared by value
  path across every tree. Numbers 15.3.1 drew every shape — the seventeen-pivot probe workbook included — with
  every number right and zero coordinate assertions, judged against the documents Numbers itself wrote for the
  same workbooks. **Of several summarised values the first is kept and the rest are dropped, out loud**: the value
  lanes of a rebuilt pivot all share one placeholder id and cannot be told apart, a document this writer builds is
  always rebuilt on open, and every arrangement measured (value order, invented lane ids, the body formulas
  Numbers itself writes) drew one value or none — Numbers' own two-value document survives only because it is
  never rebuilt. The corpus gains `pivot-mixed-15.numbers` (a both-axes, two-row-field pivot Numbers built).

- **The quote functions — `STOCK`, `STOCKH`, `CURRENCY`, `CURRENCYH`, `CURRENCYCONVERT`, `CURRENCYCODE` — have a
  settled mapping now** (spec Appendix B.27). Reading a Numbers document keeps the formula with the fetched value
  as its cache (an error stays an error); writing Numbers keeps the formula, and Numbers fetches a fresh quote on
  open (judged on 15.3.1). Excel and OpenFormula have no spelling for any of the six, so the XLSX and ODS writers
  now put the fetched value in the formula's place and say so — the same substitution Numbers itself applies when
  it exports to Excel (measured: the six flattened, `=E2*2+1` beside them kept). A quote formula with no cached
  value goes out as an empty cell rather than a wrong one. The corpus gains `stock-15.numbers`, seeded from the
  maintainer's own hand-made STOCK document.

- **An array formula in a Numbers document comes home with its range.** Numbers spreads an imported Excel array
  formula as the anchor's own formula plus an unnamed spill function (`337(anchor)`) on every covered cell; the
  reader now recognises that shape structurally, reads the covered cells as their values, and reconstructs
  `Table.arrayFormulas` — so converting such a document to `.xlsx` carries a real ranged array formula, and the
  "function id 337 is unknown" warnings are gone. The **write side stays as it was, now with a measured reason**:
  the spill function does not survive Numbers' load-time recalculation — even Numbers' own spread, version-faked
  old so the load recalculates it, loses its values on open — and every document written from the old-version
  template is recalculated by design (the template trade-off approved 2026-08-26). The warning says so now.
  Also measured and settled: **Numbers itself discards an Excel auto-filter on import** (no filter rules, hidden
  rows un-hidden), so there is no Numbers-sanctioned mapping to copy and the auto-filter warning stands. The
  corpus gains `array-15.numbers` (spec Appendix B.26).

- **The four remaining Numbers cell controls — checkbox, stepper, slider and star rating — are a word in the
  model now**: `CellControl` on `Cell.control`, read from and written to Numbers with the dial's bounds
  (minimum / maximum / increment). The sample the wiring was measured from was built by Numbers 15.3.1 itself,
  driven over AppleScript (`set format of range … to checkbox` and friends), since no Excel import can produce a
  control; and the acceptance judge asks Numbers the same way — every control cell of a SwiftSheets-written
  document answers `checkbox` / `stepper` / `slider` / `rating` to an AppleScript `format of cell` query.
  Two rules of Numbers' own carry over: cells wearing the same control share one list entry, and **a control
  cell always holds a value** — Numbers fills an untouched checkbox with false, a dial with its minimum, a
  rating with 0, and the writer does the same, so a control put on an empty cell reads back with that resting
  value rather than nil. A control on a value of the wrong kind (a checkbox on text) keeps the value and drops
  the control with a warning; writing `.xlsx` or `.ods` keeps the value and names the lost control — neither
  format has one. The format-support table grows its 47th row (cell controls — Numbers ○, Excel and ODS ×), and the
  corpus gains `controls-15.numbers` (spec Appendix B.25).

- **A list data validation and a Numbers pop-up menu are treated as the same thing**, because Numbers itself
  treats them so in both directions (measured: importing an Excel dropdown makes a pop-up menu, exporting a
  pop-up menu makes a strict inline-list dropdown). Reading a Numbers document turns each pop-up menu into a
  `.list` rule on `Sheet.dataValidations` — the choices as an inline list, spelt the way Numbers itself exports
  them — instead of a "control dropped" warning. Writing a `.list` rule whose choices are spelt in the rule
  (`"a,b,c"`) produces a real pop-up menu: Numbers opens the document without repair, offers the choices, and
  exports the rule back to Excel. A rule over empty entry rows grows the table to hold its menus; a whole-column
  rule stops at the table's edge, the way Numbers cuts one on import (measured), and the cut is reported.
  Range-sourced lists and the other validation kinds are dropped with a warning, as before — freezing a range
  into today's values would change what the rule means. Strictness and blank-allowance do not survive the trip
  because Numbers keeps every pop-up in one shape (measured with three differing rules). The corpus gains
  `popup-15.numbers`, made by Numbers 15.3.1 (spec Appendix B.24).

- **A pivot table is written to Numbers as a real Numbers pivot** — a live summary Numbers recomputes from the
  rows it is given — instead of being dropped with a warning. Measured against Numbers 15.3.1 on a workbook of
  seventeen pivots: all fifteen writable ones draw with every number right and not one assertion. What made it
  work was establishing what Numbers actually asks for as it loads, rather than comparing archives against one
  another: Numbers does not look a pivot's group-by up by the UUID written down, it **computes one from the
  table's own `table_id`** plus a sub-owner index, and ours were unrelated random UUIDs, so nothing was ever found
  and the summary drew as an empty shell. Three smaller faults followed from the same reading — the body cells
  carried formulas that evaluated to nothing and wiped their own values, a lane belonging to no group needs the
  sentinel UUID rather than a fresh one, and a pivot with no row fields lays out as one heading row over one body
  row (spec Appendix B.19).

  Written are pivots with **at most one row field, one column field and one summarised value**. Beyond that a
  Numbers pivot grows a sub-total row under every group, or two lanes on an axis that carries no group; those are
  dropped and named, as every pivot was before. Reading a Numbers file back gives the summary as an ordinary
  table, and that one-way loss is named in a warning too.

### Fixed

- **A workbook with a pivot table came out broken the second time it was saved — and the first time, if Excel had
  written it.** The pivot parts carry attributes the writer always emits itself (`applyNumberFormats`,
  `updatedVersion`, `createdVersion`, `saveData`, twelve more), but the reader's list of attributes it knows named
  only five of them, so the rest were remembered as "attributes the model cannot say" and written **a second time**
  on the next save. A repeated attribute is not well-formed XML: `XMLParser` stops with
  `NSXMLParserAttributeRedefinedError`, and Excel offers to repair the file. Our own reader then skipped the
  unreadable part with `try?`, so **the pivot table disappeared without a warning**. The writer now records the
  attribute names it actually wrote and puts back only the ones it did not write itself, so a name added to the
  writer later cannot drift out of step with a list kept somewhere else (spec Appendix B.22).
- **A part whose XML will not parse is now reported instead of being passed over.** `Workbook.read` of an `.xlsx`
  answers with a warning naming the part and what was skipped; `WorkbookReader.read` returns its warnings alongside
  the workbook, the way every other reader already did.
- **A pivot field's name was read and never written back**, so it came home as nothing on every XLSX round trip.
  The reader excluded `name` from the attributes it keeps verbatim (it has a home in the model) but the writer
  never emitted it.
- **Three things were dropped in silence on conversion**, found by checking each direction feature by feature
  against the warnings it returned:
  - array formulas written to Numbers — the anchor cell's formula travels, only the range it spilled over is lost,
    and that is now what the warning says;
  - protected ranges written to Numbers — they were folded into the sheet-protection warning, so a document that
    only had protected ranges was told nothing;
  - **a VBA project written to ODS or Numbers** — counted among "parts that cannot be carried", which made
    `WriteResult.suggest` propose `.xlsx`, a format that loses the macros just as thoroughly. Both writers now
    report it as a `.macros` loss and the suggestion is `.xlsm`.

- **`Workbook.convert` answered with half the trip.** It is the one call that never hands the workbook back, so
  the warnings the *read* made had nowhere else to surface — and a Numbers document's charts and cell controls are
  reported by the read and by nothing else, because they never reach the model for the write to report. Converting
  a document with a chart and eight cell controls to `.xlsx` came back saying **nothing at all**. The result now
  carries both halves, reading's first. `suggestion` is unchanged: which format would have kept more is a question
  about the write (spec Appendix B.23).
- **Every ODS conversion reported a calculation-setting loss, whether or not anything would behave differently.**
  The test was "do these settings differ from the model's own defaults", and LibreOffice writes its own defaults
  into every file it saves — `automatic-find-labels="false"`, `null-year="1950"`, an iteration threshold while
  iteration is off — none of which match ours. So a user who had set nothing was told something was lost, every
  time. The question is now **"will the destination read this document differently"**
  (`CalculationSettings.asAssumedOutsideODF` / `differences(from:)`), and a setting that is not in force — the
  iteration detail while iteration is off — is not counted. Each remaining difference gets its own sentence naming
  both ends (`a two-digit year starts its hundred years at 1950 here, and at 1930 there`) instead of one vague
  lump. A brand-new workbook and a LibreOffice file with nothing set both report nothing.

### Added

- `CrossFormatConversionTests` — the sweep behind the new interoperability document: every one of the nine
  direction pairs must answer each lost feature with a warning that names *that* feature, and three generations of
  the same document must stay well-formed and keep everything. Neither question had been asked before; both had
  something to say.
- `PreservationStore.hasVBAProject`, so a writer can name a macro loss for what it is.
- `CalculationSettings.asAssumedOutsideODF` and `differences(from:)` — what an application outside ODF does
  whatever the file says, and the settings that are in force here and would be read differently there.
- [docs/interoperability.html](https://nanbu.github.io/SwiftSheets/interoperability.html) — what happens to each
  format's own features when it is converted into the other two, the four possible outcomes, and the test that
  measures each claim.

### Changed

- **The README's test count is a machine-checked floor now.** The hand-written "839 tests" was 57 behind the day
  it was checked, and drifting further with every commit; the line says "800+ tests" instead, and a contract test
  (`APIContractTests.theReadmeSaysHowManyTestsThereAre`) pins that floor to the number of `@Test` declarations
  under `Tests/`, rounded down to the nearest hundred — the same recipe that keeps the version pin in step.
- **A font face the model states is now always written to Numbers, which changes how output looks.** The writer
  skipped any face equal to `Font.default.name` (Calibri, Excel's default) as "already the default", the same wrong
  baseline that made 11pt come out small in 0.7.2: the Numbers template defaults to HelveticaNeue, so a cell asking
  for Calibri was drawn in HelveticaNeue and said nothing about it. The model cannot tell "the caller asked for
  Calibri" from "the caller said nothing", so **every cell that carries a style is now written with an explicit
  Calibri** unless it names another face — Numbers documents this library writes will look like Excel's default
  rather than Numbers' own. A cell with no style at all is untouched and still inherits the template. This is a
  deliberate change of look — a pre-1.0 breaking change, listed under Changed rather than Fixed so it is not
  mistaken for a quiet bug fix.

## [0.7.2] — 2026-08-27

### Fixed

- **A cell that carried a style and no value was dropped from a Numbers document without a word.** A sheet draws
  with exactly those cells — a Gantt bar, a weekend column, a legend swatch are colour and nothing else — and the
  writer skipped them before it ever reached the fill, so the drawing arrived blank and nothing was reported. It is
  the one thing this library promises never to do. Found from Stream, whose Gantt lost 66 of a 70-row sample's
  cells; Numbers 15.3.1 rendered the result as an empty grid and now draws the whole staircase. `.xlsx` and `.ods`
  were never affected.
- **A font size of exactly 11pt was drawn a point small in Numbers.** The writer skipped any size equal to
  `Font.default.size` (Calibri 11, Excel's default) as "already the default", but the Numbers template it writes
  into defaults to HelveticaNeue 10, so the omitted 11 was not inherited back. A size the model states is now
  always written. 10pt and 12pt were never affected, which is why this hid for so long.

### Changed

- **The Numbers.app judge could answer about the wrong document.** It picks a document up through `front document`,
  so a window left from an earlier call was what a later call reported on. Two documents byte-identical in their
  archives answered differently, and a run asked to save one saved another. The judge now clears the previous
  document and, more importantly, refuses to report at all when the name it gets back is not the one it asked
  about. Readings taken before 2026-08-26 should be read in that light. It also checks that the application
  answering really is Apple's Numbers, by signature rather than by the bundle identifier it claims. Test tooling
  only — nothing in the library changed (see MAINTENANCE.md).

## [0.7.1] — 2026-08-26

### Fixed

- **A Numbers sheet's charts, images and shapes, and a cell's interactive controls, were dropped without a word.**
  A Numbers sheet is a canvas: the reader took the tables off it and discarded everything else silently, which is
  the one thing this library promises never to do. They are now reported as `dropped` warnings on `.objects` —
  reading them is a separate, larger question. The corpus gained its first fixture that is not all tables
  (`chart-and-control-15.numbers`, Numbers 15.3.1), which is how this was found and how it stays fixed.

## [0.7.0] — 2026-08-26

The release the README has been describing. Everything below landed after the `0.6.0` tag was cut and had never
been published under a version — reason enough for this release on its own.

### Added

- **ODS conditional formatting, data validation, print setup, protection, tables and pivots.** All eighteen rule
  kinds round-trip; LibreOffice rebuilds every one when it converts to XLSX. Written as LibreOffice's
  `calcext:conditional-formats`, read from both that and ODF 1.3's own `style:map`.
- **The six things only OpenDocument has** — label ranges, the consolidation definition, the detective's arrows,
  the file-level calculation settings, a free date origin, and a cell that knows its own currency. Read and
  written; reported as lost when writing to any other format.
- **ODS row groups and rich text** inside a single cell.
- **Numbers cell formatting and number formats**, in both directions — fonts, colours, fills, borders, alignment,
  wrapping. The write side creates style archives of its own.
- **Numbers formulas as formulas.** The formula tree is turned into the postfix node array Numbers evaluates, so a
  formula written from SwiftSheets computes its answer in Numbers — including one that reaches into another table.
  What has no example in the corpus (defined names, unknown functions, whole-column ranges, intersection / union)
  falls back to the cached value with a `degraded` warning naming what stopped it.
- **Numbers conditional formatting.** The fourteen `predicate_type` values Apple left unnamed were observed, not
  guessed, by round-tripping one rule kind per column through Numbers 15.3.1.
- **Numbers hyperlinks, formatting runs, notes**, and the 1904 date origin.
- **`docs/format-support.html`** — what each format actually carries, across 46 features, measured rather than
  claimed, and checked by `FormatSupportTests` so the table cannot drift from the code.
- **Numbers.app as a fourth external judge** (`Tests/NumbersParity/verify_with_numbers_app.py`). It opens what
  SwiftSheets wrote, is asked what it sees, and is made to save it again. It rejected a document the other three
  judges had passed.
- **Continuous integration** — build and test on macOS for every push and pull request.
- **Published documents** at <https://nanbu.github.io/SwiftSheets/>; the two design documents used to be readable
  only by downloading the repository.

### Fixed

- A decorative `%` in a Numbers number format (`0"%"`) was read back as a real percentage, multiplying values by
  100. Reported by a user of the library.
- Numbers refused documents SwiftSheets wrote with more than one sheet or table: two defects in the copied
  subgraph's table of contents and ordering, which only an application reading the package's own index could see.
- Adding a hyperlink to a cell turned its value into text.
- A style applied to a whole cell was read back as an in-cell formatting run.

### Performance

- Numbers writing: **28 s → 2 s**.

## [0.6.0] — 2026-08-24

- The nine features openpyxl had and SwiftSheets did not (spec Appendix B.15): named styles, cell notes, the
  intersection operator in both dialects, array-formula ranges, header/footer, page breaks, auto-filter conditions
  and sort state, and the data-validation write API.
- Encrypted packages and legacy `.xls` now throw `unsupportedFeature` rather than looking corrupt.
- Property-based tests and a fuzz campaign; a formula-parser crash and a round-trip fixed-point break found and fixed.
- A second or later table on one sheet was silently dropped when writing XLSX / ODS / CSV — now a `dropped` warning.
- `SheetNumbers` resources moved to `.process`, which had been breaking codesign on iOS.
- The repository became a public one: contribution policy, security policy, issue forms.

## [0.3.0] — 2026-08-23

- **Breaking:** the API was settled before 1.0 (spec Appendix B.11) — reading answers with a `ReadResult`, ranges
  became lazy views, and the discriminations were unified.
- Five families of crash on malformed input closed, and a cap put on decompression (spec §12).
- Memory: a `Cell` no longer carries its own style — **496 → 24 bytes**; temporary copies removed from read and write.
- ODS merges could disappear, and a merge covering the whole sheet crashed the writer.

## [0.2.1] — 2026-08-22

- Numbers judged our documents "damaged", and Excel asked to repair our XLSX. Both were missing pieces, now written.

## [0.2.0] — 2026-08-22

- `SheetODS` and `SheetNumbers` targets — the first ODS and Numbers support (spec Appendix B.8), with `NOTICE`
  and `MAINTENANCE.md` recording where the Numbers schema comes from.
- ODS auto-filters; East Asian number formats named explicitly in code.

## [0.1.0] — 2026-08-22

- First public version: `SheetCore`, `SheetXLSX`, `SheetCSV` and the `SwiftSheets` facade — the format-neutral
  model, XLSX / XLSM round-trip preservation (F3), CSV / TSV, the formula AST, and the openpyxl parity ledger.

---

### On the missing 0.4.0 and 0.5.0

Both existed as working version numbers in the source tree while the features of 0.6.0 were being written, and
neither was ever tagged or released. Nothing is missing from the history: the work they carried is listed under
0.6.0 above. They are skipped here rather than invented after the fact.

[Unreleased]: https://github.com/nanbu/SwiftSheets/compare/2.1.1...HEAD
[2.1.1]: https://github.com/nanbu/SwiftSheets/compare/2.1.0...2.1.1
[2.1.0]: https://github.com/nanbu/SwiftSheets/compare/2.0.0...2.1.0
[2.1.0-rc.1]: https://github.com/nanbu/SwiftSheets/compare/2.0.0...2.1.0-rc.1
[2.0.0]: https://github.com/nanbu/SwiftSheets/compare/1.2.0...2.0.0
[1.2.0]: https://github.com/nanbu/SwiftSheets/compare/1.1.1...1.2.0
[1.1.1]: https://github.com/nanbu/SwiftSheets/compare/1.1.0...1.1.1
[1.1.0]: https://github.com/nanbu/SwiftSheets/compare/1.0.0...1.1.0
[1.0.0]: https://github.com/nanbu/SwiftSheets/compare/0.28.0...1.0.0
[0.28.0]: https://github.com/nanbu/SwiftSheets/compare/0.27.0...0.28.0
[0.27.0]: https://github.com/nanbu/SwiftSheets/compare/0.26.0...0.27.0
[0.26.0]: https://github.com/nanbu/SwiftSheets/compare/0.25.0...0.26.0
[0.25.0]: https://github.com/nanbu/SwiftSheets/compare/0.24.0...0.25.0
[0.24.0]: https://github.com/nanbu/SwiftSheets/compare/0.23.0...0.24.0
[0.23.0]: https://github.com/nanbu/SwiftSheets/compare/0.22.0...0.23.0
[0.22.0]: https://github.com/nanbu/SwiftSheets/compare/0.21.0...0.22.0
[0.21.0]: https://github.com/nanbu/SwiftSheets/compare/0.20.0...0.21.0
[0.20.0]: https://github.com/nanbu/SwiftSheets/compare/0.19.1...0.20.0
[0.19.1]: https://github.com/nanbu/SwiftSheets/compare/0.19.0...0.19.1
[0.19.0]: https://github.com/nanbu/SwiftSheets/compare/0.18.0...0.19.0
[0.18.0]: https://github.com/nanbu/SwiftSheets/compare/0.17.2...0.18.0
[0.17.2]: https://github.com/nanbu/SwiftSheets/compare/0.17.1...0.17.2
[0.17.1]: https://github.com/nanbu/SwiftSheets/compare/0.17.0...0.17.1
[0.17.0]: https://github.com/nanbu/SwiftSheets/compare/0.16.1...0.17.0
[0.16.1]: https://github.com/nanbu/SwiftSheets/compare/0.16.0...0.16.1
[0.16.0]: https://github.com/nanbu/SwiftSheets/compare/0.15.0...0.16.0
[0.15.0]: https://github.com/nanbu/SwiftSheets/compare/0.14.0...0.15.0
[0.14.0]: https://github.com/nanbu/SwiftSheets/compare/0.13.0...0.14.0
[0.13.0]: https://github.com/nanbu/SwiftSheets/compare/0.12.0...0.13.0
[0.12.0]: https://github.com/nanbu/SwiftSheets/compare/0.11.2...0.12.0
[0.11.2]: https://github.com/nanbu/SwiftSheets/compare/0.11.1...0.11.2
[0.11.1]: https://github.com/nanbu/SwiftSheets/compare/0.11.0...0.11.1
[0.11.0]: https://github.com/nanbu/SwiftSheets/compare/0.10.0...0.11.0
[0.10.0]: https://github.com/nanbu/SwiftSheets/compare/0.9.0...0.10.0
[0.9.0]: https://github.com/nanbu/SwiftSheets/compare/0.8.0...0.9.0
[0.8.0]: https://github.com/nanbu/SwiftSheets/compare/0.7.2...0.8.0
[0.7.2]: https://github.com/nanbu/SwiftSheets/compare/0.7.1...0.7.2
[0.7.1]: https://github.com/nanbu/SwiftSheets/compare/0.7.0...0.7.1
[0.7.0]: https://github.com/nanbu/SwiftSheets/compare/0.6.0...0.7.0
[0.6.0]: https://github.com/nanbu/SwiftSheets/compare/0.3.0...0.6.0
[0.3.0]: https://github.com/nanbu/SwiftSheets/compare/0.2.1...0.3.0
[0.2.1]: https://github.com/nanbu/SwiftSheets/compare/0.2.0...0.2.1
[0.2.0]: https://github.com/nanbu/SwiftSheets/compare/0.1.0...0.2.0
[0.1.0]: https://github.com/nanbu/SwiftSheets/releases/tag/0.1.0
