import Foundation
#if canImport(FoundationXML)
import FoundationXML   // where Foundation is split, the XML parser lives in its own module
#endif
import SheetCore

final class RelsParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    var rels: [Relationship] = []
    func start(_ name: String, _ a: [String: String]) {
        if name == "Relationship", let id = a["Id"], let type = a["Type"], let target = a["Target"] {
            rels.append(Relationship(id: id, type: type, target: target, targetMode: a["TargetMode"]))
        }
    }
}

final class ContentTypesParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    var defaults: [String: String] = [:]
    var overrides: [String: String] = [:]
    func start(_ name: String, _ a: [String: String]) {
        switch name {
        case "Default": if let e = a["Extension"], let t = a["ContentType"] { defaults[e.lowercased()] = t }
        case "Override": if let p = a["PartName"], let t = a["ContentType"] { overrides[p.hasPrefix("/") ? String(p.dropFirst()) : p] = t }
        default: break
        }
    }
}

/// xl/externalLinks/externalLinkN.xml (B.78): the cached sheet names and the relationship that names the file.
final class ExternalLinkParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    var sheetNames: [String] = []
    var bookRelID: String?
    func start(_ name: String, _ a: [String: String]) {
        switch name {
        case "externalBook": bookRelID = a["r:id"] ?? a.first { $0.key.hasSuffix(":id") }?.value
        case "sheetName": if let v = a["val"] { sheetNames.append(v) }
        default: break
        }
    }
    func text(_ s: String) {}
    func end(_ name: String) {}
}

/// xl/workbook.xml: sheets, names, flags — and every child the model has no home for, kept verbatim.
final class WorkbookXMLParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    struct SheetInfo { let name: String; let rId: String; let sheetId: Int?; let state: SheetState }
    static let knownChildren: Set<String> = ["workbookPr", "workbookProtection", "bookViews", "sheets", "definedNames", "calcPr", "pivotCaches"]
    var sheets: [SheetInfo] = []
    var date1904 = false
    var codeName: String?
    var workbookPrAttributes: [String: String] = [:]
    var activeTab = 0
    var definedNames: [String: String] = [:]
    var protection = WorkbookProtection()
    /// Every attribute of `<calcPr>`: the four the model reads (iteration and full precision, spec Appendix
    /// B.40.4) and the rest, carried for a same-format write.
    var calcPrAttributes: [String: String] = [:]
    /// `<pivotCache cacheId r:id>` — the caches the workbook declares, in order.
    var pivotCaches: [(cacheId: Int, rId: String)] = []
    /// Sheet-scoped names: localSheetId → (name → text).
    var localNames: [Int: [String: String]] = [:]
    var fragments: [XMLFragment] = []
    private var depth = 0
    private var currentName: String?
    private var currentLocal: Int?
    private var nameText = ""

    func start(_ name: String, _ a: [String: String]) {
        depth += 1
        if depth == 2, !WorkbookXMLParser.knownChildren.contains(name) { beginCapture(); return }
        switch name {
        case "workbookPr":
            let v = a["date1904"]?.lowercased(); date1904 = v == "1" || v == "true"; codeName = a["codeName"]
            workbookPrAttributes = a.filter { $0.key != "date1904" && $0.key != "codeName" }
        case "workbookProtection":
            protection.locksStructure = XMLBool.isTrue(a["lockStructure"])
            protection.locksWindows = XMLBool.isTrue(a["lockWindows"])
            protection.locksRevision = XMLBool.isTrue(a["lockRevision"])
            protection.passwordHash = a["workbookPassword"]
            protection.revisionsPasswordHash = a["revisionsPassword"]
            protection.algorithmName = a["workbookAlgorithmName"]; protection.saltedHash = a["workbookHashValue"]
            protection.saltValue = a["workbookSaltValue"]; protection.spinCount = Int(a["workbookSpinCount"] ?? "")
        case "pivotCache":
            let rId = a["r:id"] ?? a.first { $0.key.hasSuffix(":id") }?.value ?? ""
            if let id = Int(a["cacheId"] ?? "") { pivotCaches.append((id, rId)) }
        case "workbookView": activeTab = Int(a["activeTab"] ?? "0") ?? 0
        case "calcPr": calcPrAttributes = a
        case "sheet":
            let rId = a["r:id"] ?? a.first { $0.key.hasSuffix(":id") }?.value ?? a["id"] ?? ""
            let state = SheetState(rawValue: a["state"] ?? "visible") ?? .visible
            sheets.append(SheetInfo(name: a["name"] ?? "", rId: rId, sheetId: Int(a["sheetId"] ?? ""), state: state))
        case "definedName": currentName = a["name"]; currentLocal = a["localSheetId"].flatMap { Int($0) }; nameText = ""
        default: break
        }
    }
    func text(_ s: String) { if currentName != nil { nameText += s } }
    func end(_ name: String) {
        depth -= 1
        guard name == "definedName", let n = currentName else { return }
        if let i = currentLocal { localNames[i, default: [:]][n] = nameText } else { definedNames[n] = nameText }
        currentName = nil
    }
    func captured(_ fragment: XMLFragment) { depth -= 1; fragments.append(fragment) }
}

/// The `<rPh>` runs and `<phoneticPr>` of one string, as the shared-string and inline-string parsers collect them;
/// `phoneticPr@fontId` is resolved against the style table once that has been read (spec Appendix B.70).
struct PhoneticCollector {
    var runs: [PhoneticText.Run] = []
    var kind = PhoneticText.Kind.fullwidthKatakana
    var alignment = PhoneticText.Alignment.left
    var fontID: Int?
    private(set) var hasProperties = false
    var runStart = 0, runEnd = 0, runText = ""
    var inRPh = false

    mutating func reset() { self = PhoneticCollector() }
    mutating func begin(_ name: String, _ a: [String: String]) -> Bool {
        switch name {
        case "rPh": inRPh = true; runText = ""; runStart = Int(a["sb"] ?? "") ?? 0; runEnd = Int(a["eb"] ?? "") ?? runStart; return true
        case "phoneticPr":
            hasProperties = true
            fontID = Int(a["fontId"] ?? "")
            if let k = a["type"].flatMap(PhoneticText.Kind.init(rawValue:)) { kind = k }
            if let al = a["alignment"].flatMap(PhoneticText.Alignment.init(rawValue:)) { alignment = al }
            return true
        default: return false
        }
    }
    mutating func endRPh() {
        // a file may say eb < sb or a negative sb; a range cannot, so the span is clamped rather than trapped on
        let lower = max(runStart, 0)
        runs.append(PhoneticText.Run(runText, over: lower..<max(runEnd, lower))); inRPh = false
    }
    var isEmpty: Bool { runs.isEmpty && !hasProperties }
    /// Nil when the string carries no phonetic guide at all.
    func phonetic(fonts: [Font]) -> PhoneticText? {
        guard !isEmpty else { return nil }
        // font 0 is the workbook's default font, which the model spells nil (and the writer writes back as 0)
        let font = fontID.flatMap { $0 == 0 ? nil : (fonts.indices.contains($0) ? fonts[$0] : nil) }
        return PhoneticText(runs: runs, kind: kind, alignment: alignment, font: font)
    }
}

/// sharedStrings.xml → values. Plain `<t>` → .text; `<r>` runs → .richText; `<rPh>` / `<phoneticPr>` (furigana)
/// → `phonetics`, entry by entry (spec Appendix B.70).
final class SharedStringsParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    var strings: [CellValue] = []
    /// The phonetic guides of the entries of `strings` that carry one, by entry index; resolved by
    /// `resolvedPhonetics(fonts:)`. Only those entries: a slot per entry cost about 80 bytes each (spec Appendix B.93).
    private var collectors: [Int: PhoneticCollector] = [:]
    private var runs: [TextRun] = []
    private var plain = ""
    private var current = ""
    private var inSI = false, inT = false, inR = false, inRPr = false, hasRuns = false
    private var skipDepth = 0
    private var runFont: Font?
    private var fontParser = FontAttributes()
    private var phonetic = PhoneticCollector()

    func start(_ name: String, _ a: [String: String]) {
        if skipDepth > 0 { skipDepth += 1; return }
        if inSI, phonetic.begin(name, a) { return }
        switch name {
        case "si": inSI = true; runs = []; plain = ""; hasRuns = false; phonetic.reset()
        case "r": inR = true; current = ""; runFont = nil; hasRuns = true
        case "rPr": inRPr = true; fontParser = FontAttributes()
        case "t" where inSI: inT = true
        default:
            if inRPr { fontParser.apply(name, a) }
        }
    }
    func text(_ s: String) {
        guard inT, skipDepth == 0 else { return }
        if phonetic.inRPh { phonetic.runText += s } else if inR { current += s } else { plain += s }
    }
    func end(_ name: String) {
        if skipDepth > 0 { skipDepth -= 1; return }
        switch name {
        case "t": inT = false
        case "rPh": phonetic.endRPh()
        case "rPr": inRPr = false; runFont = fontParser.font
        case "r": runs.append(TextRun(current, font: runFont)); inR = false
        case "si":
            strings.append(hasRuns ? (runs.contains { $0.font != nil } ? .richText(runs) : .text(runs.map(\.text).joined())) : .text(plain))
            if !phonetic.isEmpty { collectors[strings.count - 1] = phonetic }
            inSI = false
        default: break
        }
    }
    /// The phonetic guides aligned with `strings`, `phoneticPr@fontId` resolved against the workbook's font table; empty
    /// when no entry carries one, which the sheet parser and the writer read as "no phonetic guide".
    func resolvedPhonetics(fonts: [Font]) -> [PhoneticText?] {
        guard !collectors.isEmpty else { return [] }
        var resolved = [PhoneticText?](repeating: nil, count: strings.count)
        for (index, collector) in collectors { resolved[index] = collector.phonetic(fonts: fonts) }
        return resolved
    }
}

/// Accumulates `<font>` / `<rPr>` children into a Font.
struct FontAttributes {
    var font = Font()
    var touched = false
    mutating func apply(_ name: String, _ a: [String: String]) {
        touched = true
        switch name {
        case "b": font.bold = a["val"].map { $0 != "0" && $0 != "false" } ?? true
        case "i": font.italic = a["val"].map { $0 != "0" && $0 != "false" } ?? true
        case "strike": font.strikethrough = a["val"].map { $0 != "0" && $0 != "false" } ?? true
        case "u": let v = a["val"] ?? "single"; font.underline = v == "none" ? nil : (Font.Underline(rawValue: v) ?? .single)   // val="none" means no underline
        case "sz": font.size = Double(a["val"] ?? "")
        case "name", "rFont": font.name = a["val"]
        case "family": font.family = Int(a["val"] ?? "")
        case "scheme": font.scheme = a["val"].flatMap(Font.Scheme.init(rawValue:))
        case "vertAlign": font.verticalAlignment = a["val"].flatMap(Font.VerticalAlignment.init(rawValue:))
        case "charset": font.charset = Int(a["val"] ?? "")
        case "color": font.color = StylesParser.color(a)
        default: break
        }
    }
}

/// styles.xml → the style tables and resolved cellXfs. Fonts / fills / borders are parsed *and* kept as raw XML,
/// and the index-referencing sections (`cellStyleXfs`, `cellStyles`, `dxfs`, `tableStyles`, `extLst`) are kept
/// verbatim, so a rewrite can keep every index the file relies on.
/// xl/theme/theme1.xml → `Theme` (B.71): the twelve scheme colours (`a:srgbClr@val`, or `a:sysClr@lastClr` for the
/// system colours dk1 / lt1) and the two scheme fonts' latin typefaces. Nil when the part names no colour scheme.
final class ThemeParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    private var scheme: [String: String] = [:]
    private var slot: String?
    private var fontSlot: String?
    private var majorFont: String?, minorFont: String?
    private var sawScheme = false
    private static let slots = ["lt1", "dk1", "lt2", "dk2", "accent1", "accent2", "accent3", "accent4", "accent5", "accent6", "hlink", "folHlink"]

    var theme: Theme? {
        guard sawScheme else { return nil }
        let colors = Self.slots.map { scheme[$0] ?? Theme.office.colors[Self.slots.firstIndex(of: $0)!] }
        return Theme(colors: colors, majorFont: majorFont, minorFont: minorFont)
    }
    func start(_ name: String, _ a: [String: String]) {
        switch name {
        case "clrScheme": sawScheme = true
        case _ where Self.slots.contains(name): slot = name
        case "srgbClr": if let slot, let v = a["val"] { scheme[slot] = v }
        case "sysClr": if let slot, let v = a["lastClr"] { scheme[slot] = v }
        case "majorFont", "minorFont": fontSlot = name
        case "latin":
            if let face = a["typeface"], !face.isEmpty {
                if fontSlot == "majorFont" { majorFont = face } else if fontSlot == "minorFont" { minorFont = face }
            }
        default: break
        }
    }
    func text(_ s: String) {}
    func end(_ name: String) {
        if Self.slots.contains(name) { slot = nil }
        if name == "majorFont" || name == "minorFont" { fontSlot = nil }
    }
}

final class StylesParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    static let preservedSections: Set<String> = ["tableStyles", "extLst"]
    var numFmts: [Int: String] = [:]
    var fonts: [Font] = []
    var fills: [Fill] = []
    var borders: [Border] = []
    var cellXfs: [CellStyle] = []
    /// The `xfId` of each cellXf, in the same order — resolved to a style name once `cellStyles` has been read.
    var cellXfNamedStyleIDs: [Int] = []
    var cellStyleXfs: [CellStyle] = []
    var cellStyleXfXML: [String] = []
    var namedStyles: [NamedStyle] = []
    /// name → index into `cellStyleXfs`; the first entry of a duplicated name wins.
    var namedStyleXfIndex: [String: Int] = [:]
    var indexedColors: [String] = []
    /// The differential formats (`<dxfs>`) — what conditional formatting, tables and colour filters paint with.
    var dxfs: [DifferentialStyle] = []
    var tables = StyleTables()
    var fragments: [XMLFragment] = []
    private var depth = 0
    private var section = ""
    private var fontAttrs = FontAttributes()
    private var fill = Fill.none
    private var pattern = PatternFill()
    private var gradient: GradientFill?
    private var gradientStop: Double?
    private var inPatternFill = false
    private var border = Border()
    private var side = ""
    private var xf: CellStyle?
    private var xfIsNamedStyle = false
    private var dxf: DifferentialStyle?
    private var dxfFont: DifferentialFont?

    static func color(_ a: [String: String]) -> Color? {
        if let rgb = a["rgb"] { return .rgb(rgb.uppercased()) }
        if let t = a["theme"], let i = Int(t) { return .theme(i, tint: Double(a["tint"] ?? "0") ?? 0) }
        if let idx = a["indexed"], let i = Int(idx) { return .indexed(i) }
        if a["auto"] != nil { return .auto }
        return nil
    }

    func start(_ name: String, _ a: [String: String]) {
        depth += 1
        if depth == 2, StylesParser.preservedSections.contains(name) { beginCapture(); return }
        switch name {
        case "numFmts", "fonts", "fills", "borders", "cellXfs", "cellStyleXfs", "cellStyles", "colors", "dxfs": section = name
        case "dxf" where section == "dxfs" && depth == 3:
            // parsed *and* kept verbatim: the entries are index-referenced from conditional formats, tables and
            // colour filters, so an untouched one is re-emitted exactly as the file had it
            dxf = DifferentialStyle(); dxfFont = nil; pattern = PatternFill(); gradient = nil; border = Border()
            beginCapture(deliveringEvents: true)
        case _ where section == "dxfs" && dxf != nil: applyDXF(name, a)
        case "numFmt": if let id = Int(a["numFmtId"] ?? ""), let code = a["formatCode"] { numFmts[id] = code }
        case "rgbColor" where section == "colors": if let rgb = a["rgb"] { indexedColors.append(rgb.uppercased()) }
        case "font" where section == "fonts" && depth == 3: fontAttrs = FontAttributes(); beginCapture(deliveringEvents: true)
        case "fill" where section == "fills" && depth == 3:
            fill = .none; pattern = PatternFill(); gradient = nil
            beginCapture(deliveringEvents: true)
        case "patternFill" where section == "fills":
            inPatternFill = true
            pattern.patternType = PatternFill.PatternType(rawValue: a["patternType"] ?? "none") ?? .none
        case "fgColor" where inPatternFill: pattern.foregroundColor = StylesParser.color(a)
        case "bgColor" where inPatternFill: pattern.backgroundColor = StylesParser.color(a)
        case "gradientFill" where section == "fills":
            gradient = GradientFill(kind: GradientFill.Kind(rawValue: a["type"] ?? "linear") ?? .linear,
                                    degree: Double(a["degree"] ?? "") ?? 0, left: Double(a["left"] ?? "") ?? 0,
                                    right: Double(a["right"] ?? "") ?? 0, top: Double(a["top"] ?? "") ?? 0,
                                    bottom: Double(a["bottom"] ?? "") ?? 0)
        case "stop" where gradient != nil: gradientStop = Double(a["position"] ?? "") ?? 0
        case "color" where gradientStop != nil:
            if let c = StylesParser.color(a) { gradient!.stops.append(GradientFill.Stop(gradientStop!, c)) }
        case "border" where section == "borders" && depth == 3:
            border = Border()
            border.diagonalUp = XMLBool.isTrue(a["diagonalUp"]); border.diagonalDown = XMLBool.isTrue(a["diagonalDown"]); border.outline = XMLBool.isNotFalse(a["outline"])
            beginCapture(deliveringEvents: true)
        case "left", "right", "top", "bottom", "diagonal":
            guard section == "borders" else { return }
            side = name
            let s = Side(style: a["style"].flatMap(Side.Style.init(rawValue:)), color: nil)
            setSide(s)
        case "color" where section == "borders" && !side.isEmpty:
            var s = currentSide(); s.color = StylesParser.color(a); setSide(s)
        case "xf" where section == "cellStyleXfs" && depth == 3:
            xf = parsedXF(a)
            xfIsNamedStyle = true
            beginCapture(deliveringEvents: true)
        case "cellStyle" where section == "cellStyles":
            guard let name = a["name"] else { return }
            let xfId = Int(a["xfId"] ?? "0") ?? 0
            let style = cellStyleXfs.indices.contains(xfId) ? cellStyleXfs[xfId] : CellStyle()
            guard namedStyleXfIndex[name] == nil else { return }   // a duplicated name: the first wins
            namedStyleXfIndex[name] = xfId
            namedStyles.append(NamedStyle(name: name, style: style, builtinID: Int(a["builtinId"] ?? ""),
                                          hidden: XMLBool.isTrue(a["hidden"])))
        case "xf" where section == "cellXfs":
            cellXfNamedStyleIDs.append(Int(a["xfId"] ?? "0") ?? 0)
            xf = parsedXF(a)
        case "alignment" where xf != nil:
            xf!.alignment = Alignment(horizontal: a["horizontal"].flatMap(Alignment.Horizontal.init(rawValue:)),
                                      vertical: a["vertical"].flatMap(Alignment.Vertical.init(rawValue:)),
                                      wrapsText: XMLBool.isTrue(a["wrapText"]), shrinksToFit: XMLBool.isTrue(a["shrinkToFit"]),
                                      indent: Int(a["indent"] ?? "0") ?? 0, textRotation: Int(a["textRotation"] ?? "0") ?? 0)
        case "protection" where xf != nil:
            xf!.protection = Protection(locked: XMLBool.isNotFalse(a["locked"]), hidden: XMLBool.isTrue(a["hidden"]))
        default:
            if section == "fonts" { fontAttrs.apply(name, a) }
        }
    }

    /// One element inside a `<dxf>`. Only the attributes present are overrides; the rest is left to the cell.
    private func applyDXF(_ name: String, _ a: [String: String]) {
        switch name {
        case "font": dxfFont = DifferentialFont()
        case "b" where dxfFont != nil: dxfFont!.bold = XMLBool.isNotFalse(a["val"])
        case "i" where dxfFont != nil: dxfFont!.italic = XMLBool.isNotFalse(a["val"])
        case "strike" where dxfFont != nil: dxfFont!.strikethrough = XMLBool.isNotFalse(a["val"])
        case "u" where dxfFont != nil:
            let v = a["val"] ?? "single"
            dxfFont!.underline = v == "none" ? nil : (Font.Underline(rawValue: v) ?? .single)
        case "sz" where dxfFont != nil: dxfFont!.size = Double(a["val"] ?? "")
        case "name" where dxfFont != nil: dxfFont!.name = a["val"]
        case "vertAlign" where dxfFont != nil: dxfFont!.verticalAlignment = a["val"].flatMap(Font.VerticalAlignment.init(rawValue:))
        case "color" where dxfFont != nil && side.isEmpty && gradientStop == nil: dxfFont!.color = StylesParser.color(a)
        case "numFmt": dxf!.numberFormat = a["formatCode"]
        case "patternFill": pattern.patternType = PatternFill.PatternType(rawValue: a["patternType"] ?? "none") ?? .none
        case "fgColor": pattern.foregroundColor = StylesParser.color(a)
        case "bgColor": pattern.backgroundColor = StylesParser.color(a)
        case "gradientFill":
            gradient = GradientFill(kind: GradientFill.Kind(rawValue: a["type"] ?? "linear") ?? .linear,
                                    degree: Double(a["degree"] ?? "") ?? 0, left: Double(a["left"] ?? "") ?? 0,
                                    right: Double(a["right"] ?? "") ?? 0, top: Double(a["top"] ?? "") ?? 0,
                                    bottom: Double(a["bottom"] ?? "") ?? 0)
        case "stop" where gradient != nil: gradientStop = Double(a["position"] ?? "") ?? 0
        case "color" where gradientStop != nil:
            if let c = StylesParser.color(a) { gradient!.stops.append(GradientFill.Stop(gradientStop!, c)) }
        case "border":
            border = Border()
            border.diagonalUp = XMLBool.isTrue(a["diagonalUp"]); border.diagonalDown = XMLBool.isTrue(a["diagonalDown"])
            border.outline = XMLBool.isNotFalse(a["outline"])
        case "left", "right", "top", "bottom", "diagonal":
            side = name
            setSide(Side(style: a["style"].flatMap(Side.Style.init(rawValue:)), color: nil))
        case "color" where !side.isEmpty:
            var s = currentSide(); s.color = StylesParser.color(a); setSide(s)
        case "alignment":
            dxf!.alignment = Alignment(horizontal: a["horizontal"].flatMap(Alignment.Horizontal.init(rawValue:)),
                                       vertical: a["vertical"].flatMap(Alignment.Vertical.init(rawValue:)),
                                       wrapsText: XMLBool.isTrue(a["wrapText"]), shrinksToFit: XMLBool.isTrue(a["shrinkToFit"]),
                                       indent: Int(a["indent"] ?? "0") ?? 0, textRotation: Int(a["textRotation"] ?? "0") ?? 0)
        case "protection": dxf!.protection = Protection(locked: XMLBool.isNotFalse(a["locked"]), hidden: XMLBool.isTrue(a["hidden"]))
        default: break
        }
    }

    /// The formatting an `<xf>` names by index — the same resolution for `cellXfs` and `cellStyleXfs`.
    private func parsedXF(_ a: [String: String]) -> CellStyle {
        var st = CellStyle()
        let numFmt = Int(a["numFmtId"] ?? "0") ?? 0, font = Int(a["fontId"] ?? "0") ?? 0
        let fill = Int(a["fillId"] ?? "0") ?? 0, border = Int(a["borderId"] ?? "0") ?? 0
        st.numberFormat = numFmts[numFmt] ?? NumberFormat.builtin[numFmt] ?? "General"
        if fonts.indices.contains(font) { st.font = fonts[font] }
        if fills.indices.contains(fill) { st.fill = fills[fill] }
        if borders.indices.contains(border) { st.border = borders[border] }
        return st
    }

    /// Links every cellXf to the named style its `xfId` points at, once both tables have been read. An `xfId` that
    /// names nothing (out of range, or a `cellStyleXfs` entry no `cellStyle` names) leaves the cell unlinked.
    func resolveNamedStyleLinks() {
        guard !namedStyles.isEmpty else { return }
        var nameOfXf: [Int: String] = [:]
        for (name, index) in namedStyleXfIndex where nameOfXf[index] == nil { nameOfXf[index] = name }
        for i in cellXfs.indices {
            guard cellXfNamedStyleIDs.indices.contains(i), let name = nameOfXf[cellXfNamedStyleIDs[i]] else { continue }
            if name != NamedStyle.normal.name { cellXfs[i].namedStyle = name }
        }
    }

    private func currentSide() -> Side {
        switch side { case "left": border.left; case "right": border.right; case "top": border.top; case "bottom": border.bottom; default: border.diagonal }
    }
    private func setSide(_ s: Side) {
        switch side { case "left": border.left = s; case "right": border.right = s; case "top": border.top = s; case "bottom": border.bottom = s; default: border.diagonal = s }
    }

    func end(_ name: String) {
        depth -= 1
        switch name {
        case "font" where section == "fonts" && depth == 2: fonts.append(fontAttrs.font)
        case "fill" where section == "fills" && depth == 2:
            fills.append(gradient.map { Fill.gradient(GradientFill(kind: $0.kind, degree: $0.degree, left: $0.left,
                                                                   right: $0.right, top: $0.top, bottom: $0.bottom,
                                                                   stops: $0.stops)) } ?? .pattern(pattern))
            gradient = nil
        case "patternFill": inPatternFill = false
        case "stop": gradientStop = nil
        case "left", "right", "top", "bottom", "diagonal": side = ""
        case "border" where section == "borders" && depth == 2: borders.append(border)
        case "left", "right", "top", "bottom", "diagonal" where section == "dxfs": side = ""
        case "xf" where section == "cellXfs": if let xf { cellXfs.append(xf) }; xf = nil
        case "font" where section == "dxfs": dxf?.font = dxfFont; dxfFont = nil
        case "fill" where section == "dxfs":
            dxf?.fill = gradient.map { Fill.gradient($0) } ?? .pattern(pattern)
            pattern = PatternFill(); gradient = nil
        case "border" where section == "dxfs": dxf?.border = border; border = Border(); side = ""
        case "numFmts", "fonts", "fills", "borders", "cellXfs", "cellStyleXfs", "cellStyles", "colors", "dxfs": section = ""
        default: break
        }
    }

    func captured(_ fragment: XMLFragment) {
        switch fragment.element {
        case "font": tables.fontXML.append(fragment.xml)
        case "fill": tables.fillXML.append(fragment.xml)
        case "border": tables.borderXML.append(fragment.xml)
        case "xf" where xfIsNamedStyle:
            cellStyleXfs.append(xf ?? CellStyle()); cellStyleXfXML.append(fragment.xml); xf = nil; xfIsNamedStyle = false
        case "dxf":
            dxfs.append(dxf ?? DifferentialStyle()); tables.dxfXML.append(fragment.xml); dxf = nil
        default: depth -= 1; fragments.append(fragment)
        }
    }

    func style(_ index: Int) -> CellStyle { cellXfs.indices.contains(index) ? cellXfs[index] : CellStyle() }

    /// What a number under this `xf` means: a plain number, a date, or an elapsed time. Decided once per `xf`
    /// rather than once per cell — the format code has to be scanned to decide, and a sheet asks the same
    /// question a million times over a handful of formats.
    enum NumericKind { case plain, date, duration }
    private var numericKinds: [Int: NumericKind] = [:]
    func numericKind(_ index: Int) -> NumericKind {
        if let known = numericKinds[index] { return known }
        guard cellXfs.indices.contains(index) else { return .plain }   // an xf that does not exist: General, never cached
        let fmt = style(index).numberFormat
        let kind: NumericKind = NumberFormat.isTimedeltaFormat(fmt) ? .duration : NumberFormat.isDateFormat(fmt) ? .date : .plain
        numericKinds[index] = kind
        return kind
    }

    /// Fills both per-xf caches for every xf there is, so that sheet parsers running side by side only ever read
    /// them (spec Appendix B.41): after this, `sharedStyle` and `numericKind` write nothing — an index past the
    /// table answers with the default and is not cached.
    func prefill() { for i in cellXfs.indices { _ = sharedStyle(i); _ = numericKind(i) } }

    /// One shared instance per `xf`, or nil for an `xf` whose style is the default: a sheet's cells reference a
    /// handful of styles between them, each of them 384 bytes. The answer is cached either way, so a cell pointing
    /// at the default — most cells of a data export — neither copies nor compares a style. Only existing indices are
    /// cached, so after `prefill()` readers running side by side only read.
    private var sharedStyles: [Int: SharedStyle?] = [:]
    func sharedStyle(_ index: Int) -> SharedStyle? {
        if let known = sharedStyles[index] { return known }
        let s = style(index)
        let made = s == .default ? nil : SharedStyle(s)
        if cellXfs.indices.contains(index) { sharedStyles[index] = .some(made) }
        return made
    }
    /// The number-format codes in use, custom ones only (openpyxl `stylesheet.number_formats`).
    var customNumberFormats: [String] { numFmts.sorted { $0.key < $1.key }.map(\.value).filter { !NumberFormat.isBuiltin($0) } }

    /// The source tables, for seeding a rewrite so every index stays valid.
    var styleTables: StyleTables {
        var t = tables
        t.fonts = fonts; t.fills = fills; t.borders = borders
        t.numberFormats = numFmts.filter { $0.key >= NumberFormat.firstCustomID }
        t.rootAttributes = rootAttributes
        t.cellStyleXfs = cellStyleXfs
        t.cellXfs = cellXfs
        t.cellStyleXfXML = cellStyleXfXML.count == cellStyleXfs.count ? cellStyleXfXML : []
        t.namedStyleXfIndex = namedStyleXfIndex
        t.dxfs = dxfs
        if t.dxfXML.count != dxfs.count { t.dxfXML = [] }
        return t
    }
}

/// worksheet XML → Sheet. Children the model does not cover are kept as fragments, in document order.
final class SheetParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    static let knownChildren: Set<String> = ["sheetPr", "dimension", "sheetViews", "sheetFormatPr", "cols", "sheetData", "sheetProtection", "protectedRanges", "scenarios", "autoFilter", "mergeCells", "conditionalFormatting", "dataValidations", "hyperlinks", "printOptions", "pageMargins", "pageSetup", "headerFooter", "rowBreaks", "colBreaks"]
    var sheet: Sheet
    private let sst: [CellValue]
    private let phonetics: [PhoneticText?]
    private var isPhonetic = PhoneticCollector()
    private var pendingPhonetic: PhoneticText?
    private let styles: StylesParser
    private let epoch: DateEpoch
    private let dataOnly: Bool
    private var hyperlinkRels: [String: String] = [:]

    private var depth = 0
    private var currentRow = 0, lastColumn = 0   // screen numbers; a <row> without r= follows the previous one
    private var cellRef: CellRef?
    private var cellType = "", cellStyle = 0
    private var vText = "", fText = "", isText = ""
    private var inV = false, inF = false, inIS = false, inT = false
    private var isRuns: [TextRun] = [], isHasRuns = false, inR = false, inRPr = false, runText = "", runFont: FontAttributes?
    private var skipDepth = 0
    private var formulaType: String?
    private var formulaRef: String?
    private var sharedFormulaIndex: String?
    private var sharedFormulas: [String: (FormulaExpr, CellRef)] = [:]
    private var headerFooterPart: String?
    private var headerFooterText = ""
    private var breakAxis: String?
    private var filterColumn: FilterColumn?
    private var inSortState = false
    private var scenario: Scenario?
    private var conditional: ConditionalFormatting?
    private var cfRule: ConditionalFormattingRule?
    private var cfValues: [ConditionalValue] = []
    private var cfColors: [Color] = []
    private var cfIconSet: IconSet?
    private var cfDataBar: DataBar?
    private var cfFormula: Bool = false
    private var cfFormulaText = ""
    private var unmodelledConditional = false
    private var inCfExtension = false, cfExtensionField = false, cfExtensionText = ""
    private var validation: DataValidation?
    private var validationFormula: Int?          // 1 or 2 while inside <formula1> / <formula2>
    private var validationFormulaText = ""
    private var unmodelledValidation = false
    /// The cell between `<c>` and `</c>`: its style is known at the start, its value at the end.
    private var pendingCell = Cell()
    /// The cells the read may still hold, shared with the sheets parsed beside this one, and the part of it this
    /// sheet has taken (spec Appendix B.90); nil when no limit is set.
    var budget: CellBudget?
    private var allowance = 0
    /// Whether the walk stopped because the budget was spent — the one stop that is not an error.
    private(set) var stoppedAtCellLimit = false
    /// Gives the budget back what this sheet took and did not use, once its part has been read.
    func returnUnusedAllowance() { budget?.giveBack(allowance); allowance = 0 }
    /// One cell from the budget for a cell stored outside `</c>`; false once it is spent, and the next `</c>` stops the walk.
    private func takeFromCellBudget() -> Bool {
        guard let budget else { return true }
        if allowance == 0 { allowance = budget.take() }
        guard allowance > 0 else { return false }
        allowance -= 1
        return true
    }

    init(name: String, sst: [CellValue], phonetics: [PhoneticText?] = [], styles: StylesParser, epoch: DateEpoch, dataOnly: Bool, rels: [Relationship]) {
        self.sheet = Sheet(name: name); self.sst = sst; self.phonetics = phonetics; self.styles = styles; self.epoch = epoch; self.dataOnly = dataOnly
        for r in rels where r.type.hasSuffix("/hyperlink") { hyperlinkRels[r.id] = r.target }
    }

    func start(_ name: String, _ a: [String: String]) {
        depth += 1
        if depth == 2, !SheetParser.knownChildren.contains(name) { beginCapture(); return }
        if skipDepth > 0 { skipDepth += 1; return }
        switch name {
        case "outlinePr": sheet.properties.summaryBelow = XMLBool.isNotFalse(a["summaryBelow"]); sheet.properties.summaryRight = XMLBool.isNotFalse(a["summaryRight"])
        case "tabColor": sheet.properties.tabColor = StylesParser.color(a)
        case "dimension": sheet.declaredDimension = a["ref"].flatMap(CellRange.init)
        case "sheetPr": sheet.properties.codeName = a["codeName"]; sheet.properties.filterMode = a["filterMode"].map { $0 == "1" || $0 == "true" }
        case "pageSetUpPr": sheet.properties.fitsToPage = a["fitToPage"].map { $0 == "1" || $0 == "true" }
        case "sheetView":
            sheet.view.showsGridLines = XMLBool.isNotFalse(a["showGridLines"])
            sheet.view.zoomScale = Int(a["zoomScale"] ?? "100") ?? 100
            sheet.view.tabSelected = XMLBool.isTrue(a["tabSelected"])
            sheet.view.showsRowColumnHeaders = XMLBool.isNotFalse(a["showRowColHeaders"])
            sheet.view.showsZeros = XMLBool.isNotFalse(a["showZeros"])
            sheet.view.rightToLeft = XMLBool.isTrue(a["rightToLeft"])
            sheet.view.topLeftCell = a["topLeftCell"].flatMap { CellRef($0) }.flatMap { $0 == CellRef(row: 1, column: 1) ? nil : $0 }
            sheet.view.kind = a["view"].flatMap { SheetView.Kind(rawValue: $0) } ?? .normal
        case "selection": if let ac = a["activeCell"] { sheet.view.activeCell = ac }; if let sq = a["sqref"] { sheet.view.selectedRanges = sq }
        case "sheetFormatPr":
            var f = SheetFormatProperties()
            f.baseColumnWidth = Int(a["baseColWidth"] ?? "") ?? f.baseColumnWidth; f.defaultColumnWidth = Double(a["defaultColWidth"] ?? "")
            f.defaultRowHeight = Double(a["defaultRowHeight"] ?? "") ?? f.defaultRowHeight
            f.customHeight = XMLBool.isTrue(a["customHeight"]); f.zeroHeight = XMLBool.isTrue(a["zeroHeight"])
            sheet.sheetFormat = f
        case "pane": if a["state"] == "frozen" || a["state"] == "frozenSplit", let tl = a["topLeftCell"] { sheet.freezePanes = CellRef(tl) }
        case "col":
            // a range that runs backwards or starts past the last column names no column (spec B.116)
            guard let mn = Int(a["min"] ?? ""), let mx = Int(a["max"] ?? ""), mn >= 1, mn <= mx, mn <= CellRef.maxColumn else { return }
            var d = ColumnDimension()
            d.width = Double(a["width"] ?? ""); d.hidden = XMLBool.isTrue(a["hidden"]); d.outlineLevel = Int(a["outlineLevel"] ?? "0") ?? 0
            d.collapsed = XMLBool.isTrue(a["collapsed"]); d.bestFit = XMLBool.isTrue(a["bestFit"])
            if let st = Int(a["style"] ?? ""), st > 0 { d.style = styles.style(st) }
            for c in mn...Swift.min(mx, CellRef.maxColumn) { sheet.table.columnDimensions[c] = d }
        case "row":
            // `r` may be written with an exponent ("1.048573e6"); a non-integral value is invalid (openpyxl raises).
            if let r = a["r"] { guard let n = SheetParser.rowNumber(r) else { fail(.malformedPart(path: "worksheet", detail: "invalid row number \(r)")); return }; currentRow = n } else { currentRow += 1 }
            lastColumn = 0
            sheet.table.nextAppendRow = currentRow + 1
            var d = RowDimension()
            if XMLBool.isTrue(a["customHeight"]) || a["ht"] != nil { d.height = Double(a["ht"] ?? "") }
            d.hidden = XMLBool.isTrue(a["hidden"]); d.outlineLevel = Int(a["outlineLevel"] ?? "0") ?? 0; d.collapsed = XMLBool.isTrue(a["collapsed"])
            d.thickTop = XMLBool.isTrue(a["thickTop"]); d.thickBottom = XMLBool.isTrue(a["thickBot"])
            if let st = Int(a["s"] ?? ""), st > 0 { d.style = styles.style(st) }
            if !d.isDefault { sheet.table.rowDimensions[currentRow] = d }
        case "c":
            // a <c> a malformed file never closed: stored as it was opened, the way every <c> used to be
            if let open = cellRef, takeFromCellBudget() { sheet.table.store(pendingCell, at: open) }
            if let r = a["r"], let ref = CellRef(r) { cellRef = ref; if ref.row != currentRow { currentRow = ref.row } }
            else { cellRef = CellRef(row: currentRow, column: lastColumn + 1) }
            lastColumn = cellRef!.column
            if a["cm"] != nil || a["vm"] != nil {
                sheet.table.xlsxCellMetadata[cellRef!] = XLSXCellMetadata(cell: a["cm"], value: a["vm"])
            }
            cellType = a["t"] ?? "n"; cellStyle = Int(a["s"] ?? "0") ?? 0
            vText = ""; fText = ""; isText = ""; formulaType = nil; formulaRef = nil; sharedFormulaIndex = nil
            // every <c> exists, even without a value: the cell is kept here and stored once, when it ends — value(at:)
            // never reads the table's cell, and hyperlinks, which do, are read after sheetData
            pendingCell = Cell()
            pendingCell.sharedStyle = styles.sharedStyle(cellStyle)
        case "v": inV = true
        case "f": inF = true; formulaType = a["t"]; formulaRef = a["ref"]; sharedFormulaIndex = a["si"]
        case "is": inIS = true; isRuns = []; isHasRuns = false; isPhonetic.reset()
        case "rPh" where inIS, "phoneticPr" where inIS: _ = isPhonetic.begin(name, a)
        case "r" where inIS: inR = true; isHasRuns = true; runText = ""; runFont = nil
        case "rPr" where inIS: inRPr = true; runFont = FontAttributes()
        case "t" where inIS: inT = true
        case "rPh": skipDepth = 1
        case _ where inRPr: runFont?.apply(name, a)
        case "mergeCell": if let r = a["ref"].flatMap(CellRange.init) { sheet.table.merges.append(r) }
        case "autoFilter":
            sheet.autoFilter = a["ref"].flatMap(CellRange.init)
            // the conditions inside are read into the model *and* captured: `captured(_:)` throws the capture away
            // unless the file uses a filter kind the model cannot say
            if depth == 2 { beginCapture(deliveringEvents: true) }
        case "filterColumn":
            filterColumn = FilterColumn(columnOffset: Int(a["colId"] ?? "") ?? 0, buttonHidden: XMLBool.isTrue(a["hiddenButton"]),
                                        buttonShown: XMLBool.isNotFalse(a["showButton"]))
        case "filters" where filterColumn != nil:
            filterColumn!.includesBlanks = XMLBool.isTrue(a["blank"])
            filterColumn!.calendarType = a["calendarType"]
        case "filter" where filterColumn != nil: if let v = a["val"] { filterColumn!.values.append(v) }
        case "dateGroupItem" where filterColumn != nil:
            guard let year = Int(a["year"] ?? ""),
                  let grouping = a["dateTimeGrouping"].flatMap(DateGroup.Grouping.init(rawValue:)) else { return }
            filterColumn!.dateGroups.append(DateGroup(grouping: grouping, year: year, month: Int(a["month"] ?? ""),
                                                      day: Int(a["day"] ?? ""), hour: Int(a["hour"] ?? ""),
                                                      minute: Int(a["minute"] ?? ""), second: Int(a["second"] ?? "")))
        case "customFilters" where filterColumn != nil: filterColumn!.matchesAllConditions = XMLBool.isTrue(a["and"])
        case "customFilter" where filterColumn != nil:
            let op = FilterCondition.Comparison(rawValue: a["operator"] ?? "equal") ?? .equal
            filterColumn!.conditions.append(FilterCondition(op, a["val"] ?? ""))
        case "top10" where filterColumn != nil:
            filterColumn!.rank = RankFilter(count: Double(a["val"] ?? "") ?? 10, top: XMLBool.isNotFalse(a["top"]),
                                              percent: XMLBool.isTrue(a["percent"]), boundary: Double(a["filterVal"] ?? ""))
        case "dynamicFilter" where filterColumn != nil:
            if let kind = DynamicFilter.Kind(rawValue: a["type"] ?? "null") {
                filterColumn!.dynamicFilter = DynamicFilter(kind: kind, value: Double(a["val"] ?? ""),
                                                            maxValue: Double(a["maxVal"] ?? ""),
                                                            valueISO: a["valIso"], maxValueISO: a["maxValIso"])
            } else {
                sheet.hasUnmodelledFilters = true   // a name outside the schema's list: not guessed at
            }
        case "colorFilter" where filterColumn != nil:
            filterColumn!.colorFilter = ColorFilter(differentialStyleID: Int(a["dxfId"] ?? ""),
                                                    byCellColor: XMLBool.isNotFalse(a["cellColor"]))
        case "iconFilter" where filterColumn != nil:
            filterColumn!.iconFilter = IconFilter(iconSet: a["iconSet"] ?? "3TrafficLights1", iconID: Int(a["iconId"] ?? ""))
        case "sortState":
            guard let r = a["ref"].flatMap(CellRange.init) else { return }
            inSortState = true
            sheet.sortState = SortState(range: r, caseSensitive: XMLBool.isTrue(a["caseSensitive"]),
                                        byColumn: XMLBool.isTrue(a["columnSort"]))
        case "sheetProtection":
            var p = SheetProtection()
            p.enabled = XMLBool.isTrue(a["sheet"])
            p.passwordHash = a["password"]
            p.algorithmName = a["algorithmName"]; p.saltedHash = a["hashValue"]
            p.saltValue = a["saltValue"]; p.spinCount = Int(a["spinCount"] ?? "")
            // the file's booleans say what is *forbidden*; the model says what is allowed
            p.allowsSelectingLockedCells = !XMLBool.isTrue(a["selectLockedCells"])
            p.allowsSelectingUnlockedCells = !XMLBool.isTrue(a["selectUnlockedCells"])
            p.allowsFormattingCells = !XMLBool.isNotFalse(a["formatCells"])
            p.allowsFormattingColumns = !XMLBool.isNotFalse(a["formatColumns"])
            p.allowsFormattingRows = !XMLBool.isNotFalse(a["formatRows"])
            p.allowsInsertingColumns = !XMLBool.isNotFalse(a["insertColumns"])
            p.allowsInsertingRows = !XMLBool.isNotFalse(a["insertRows"])
            p.allowsInsertingHyperlinks = !XMLBool.isNotFalse(a["insertHyperlinks"])
            p.allowsDeletingColumns = !XMLBool.isNotFalse(a["deleteColumns"])
            p.allowsDeletingRows = !XMLBool.isNotFalse(a["deleteRows"])
            p.allowsSorting = !XMLBool.isNotFalse(a["sort"])
            p.allowsFiltering = !XMLBool.isNotFalse(a["autoFilter"])
            p.allowsPivotTables = !XMLBool.isNotFalse(a["pivotTables"])
            p.allowsEditingObjects = !XMLBool.isTrue(a["objects"])
            p.allowsEditingScenarios = !XMLBool.isTrue(a["scenarios"])
            sheet.protection = p
        case "protectedRange":
            guard let ranges = a["sqref"].flatMap(MultiCellRange.init) else { return }
            var r = ProtectedRange(name: a["name"] ?? "", ranges: ranges, securityDescriptor: a["securityDescriptor"])
            r.passwordHash = a["password"]; r.algorithmName = a["algorithmName"]; r.saltedHash = a["hashValue"]
            r.saltValue = a["saltValue"]; r.spinCount = Int(a["spinCount"] ?? "")
            sheet.protectedRanges.append(r)
        case "scenarios":
            sheet.scenarios.current = Int(a["current"] ?? "")
            sheet.scenarios.shown = Int(a["show"] ?? "")
            sheet.scenarios.ranges = a["sqref"].flatMap(MultiCellRange.init)
        case "scenario":
            scenario = Scenario(name: a["name"] ?? "", cells: [], locked: XMLBool.isTrue(a["locked"]),
                                hidden: XMLBool.isTrue(a["hidden"]), user: a["user"], comment: a["comment"])
        case "inputCells" where scenario != nil:
            guard let ref = a["r"].flatMap(CellRef.init) else { return }
            scenario!.cells.append(Scenario.InputCell(ref, a["val"] ?? "", deleted: XMLBool.isTrue(a["deleted"]),
                                                      undone: XMLBool.isTrue(a["undone"]),
                                                      numberFormatID: Int(a["numFmtId"] ?? "")))
        case "conditionalFormatting":
            // read into the model *and* captured, like the auto-filter: `captured(_:)` drops the capture unless a
            // rule says something the model cannot
            if depth == 2 {
                unmodelledConditional = false
                conditional = ConditionalFormatting(ranges: a["sqref"].flatMap(MultiCellRange.init) ?? MultiCellRange(),
                                                    rules: [], pivot: XMLBool.isTrue(a["pivot"]))
                if a["sqref"] == nil { unmodelledConditional = true }
                beginCapture(deliveringEvents: true)
            }
        case "cfRule" where conditional != nil:
            guard let kind = ConditionalFormattingRule.Kind(rawValue: a["type"] ?? "") else { unmodelledConditional = true; return }
            var rule = ConditionalFormattingRule(kind: kind, priority: Int(a["priority"] ?? "1") ?? 1,
                                                 stopIfTrue: XMLBool.isTrue(a["stopIfTrue"]))
            rule.operator = a["operator"].flatMap(ConditionalFormattingRule.Operator.init(rawValue:))
            rule.text = a["text"]; rule.timePeriod = a["timePeriod"].flatMap(ConditionalFormattingRule.TimePeriod.init(rawValue:))
            if a["timePeriod"] != nil, rule.timePeriod == nil { sheet.hasUnmodelledConditionalFormats = true }
            rule.rank = Int(a["rank"] ?? ""); rule.bottom = XMLBool.isTrue(a["bottom"])
            rule.percent = XMLBool.isTrue(a["percent"])
            rule.aboveAverage = XMLBool.isNotFalse(a["aboveAverage"]); rule.equalAverage = XMLBool.isTrue(a["equalAverage"])
            rule.standardDeviation = Int(a["stdDev"] ?? "")
            if let id = Int(a["dxfId"] ?? "") { rule.setSourceStyleID(id); rule.style = styles.dxfs.indices.contains(id) ? styles.dxfs[id] : nil }
            cfRule = rule; cfValues = []; cfColors = []; cfIconSet = nil; cfDataBar = nil
        case "cfvo" where cfRule != nil:
            cfValues.append(ConditionalValue(ConditionalValue.Kind(rawValue: a["type"] ?? "num") ?? .num, a["val"],
                                             greaterThanOrEqual: XMLBool.isNotFalse(a["gte"])))
        case "color" where cfRule != nil: if let c = StylesParser.color(a) { cfColors.append(c) }
        case "colorScale" where cfRule != nil: break                                  // assembled at </cfRule>
        case "dataBar" where cfRule != nil:
            cfDataBar = DataBar(color: .black, minLength: Int(a["minLength"] ?? ""), maxLength: Int(a["maxLength"] ?? ""),
                                showsValue: XMLBool.isNotFalse(a["showValue"]))
        case "iconSet" where cfRule != nil:
            cfIconSet = IconSet(name: a["iconSet"] ?? "3TrafficLights1", values: [],
                                showsValue: XMLBool.isNotFalse(a["showValue"]), percent: XMLBool.isNotFalse(a["percent"]),
                                reverse: XMLBool.isTrue(a["reverse"]))
        case "formula" where cfRule != nil: cfFormula = true; cfFormulaText = ""
        case "extLst" where cfRule != nil: inCfExtension = true
        case "extLst" where conditional != nil: unmodelledConditional = true
        case "id" where inCfExtension: cfExtensionField = true; cfExtensionText = ""
        case _ where inCfExtension && name != "ext": unmodelledConditional = true   // an extension saying more than the id
        case "dataValidations":
            // read into the model *and* captured: `captured(_:)` throws the capture away unless a rule uses
            // something the model cannot say, in which case the block is written back verbatim instead
            if depth == 2 { unmodelledValidation = false; beginCapture(deliveringEvents: true) }
        case "dataValidation":
            guard let sqref = a["sqref"], let ranges = MultiCellRange(sqref) else { unmodelledValidation = true; return }
            if !a.keys.allSatisfy(SheetParser.knownValidationAttributes.contains) { unmodelledValidation = true }
            var dv = DataValidation(kind: DataValidation.Kind(rawValue: a["type"] ?? "none") ?? .none, ranges: ranges)
            dv.operator = a["operator"].flatMap(DataValidation.Operator.init(rawValue:))
            dv.errorStyle = a["errorStyle"].flatMap(DataValidation.ErrorStyle.init(rawValue:))
            dv.allowsBlank = XMLBool.isTrue(a["allowBlank"])
            dv.hidesDropDown = XMLBool.isTrue(a["showDropDown"])          // the attribute is inverted: 1 HIDES the arrow
            dv.showsInputMessage = XMLBool.isTrue(a["showInputMessage"])
            dv.showsErrorMessage = XMLBool.isTrue(a["showErrorMessage"])
            dv.errorTitle = a["errorTitle"]; dv.error = a["error"]
            dv.promptTitle = a["promptTitle"]; dv.prompt = a["prompt"]
            dv.imeMode = a["imeMode"]
            validation = dv
        case "formula1" where validation != nil: validationFormula = 1; validationFormulaText = ""
        case "formula2" where validation != nil: validationFormula = 2; validationFormulaText = ""
        case "sortCondition" where inSortState:
            if let r = a["ref"].flatMap(CellRange.init) {
                sheet.sortState?.conditions.append(SortCondition(range: r, descending: XMLBool.isTrue(a["descending"])))
            }
        case "hyperlink":
            // `ref` may be a range ("B4:B7"); the link goes on its first cell. A link on a merged cell goes to the anchor.
            if var ref = a["ref"].flatMap(CellRange.init)?.topLeft {
                if let m = sheet.table.mergedRange(containing: ref) { ref = m.topLeft }
                let rid = a["r:id"] ?? a.first { $0.key.hasSuffix(":id") }?.value
                var link: Hyperlink?
                if let rid, let target = hyperlinkRels[rid] { link = Hyperlink(target: target, tooltip: a["tooltip"], display: a["display"]) }
                else if let loc = a["location"] { link = Hyperlink(target: loc, tooltip: a["tooltip"], display: a["display"], isInternal: true) }
                else if let display = a["display"] { link = Hyperlink(target: display, tooltip: a["tooltip"], display: display) }   // neither r:id nor location: Excel shows the display text
                if let link { var c = sheet.table[cell: ref]; c.hyperlink = link; sheet.table.store(c, at: ref) }
            }
        case "printOptions":
            sheet.printOptions.horizontalCentered = XMLBool.isTrue(a["horizontalCentered"]); sheet.printOptions.verticalCentered = XMLBool.isTrue(a["verticalCentered"])
            sheet.printOptions.headings = XMLBool.isTrue(a["headings"]); sheet.printOptions.gridLines = XMLBool.isTrue(a["gridLines"])
        case "pageMargins":
            var m = PageMargins()
            m.left = Double(a["left"] ?? "") ?? m.left; m.right = Double(a["right"] ?? "") ?? m.right; m.top = Double(a["top"] ?? "") ?? m.top
            m.bottom = Double(a["bottom"] ?? "") ?? m.bottom; m.header = Double(a["header"] ?? "") ?? m.header; m.footer = Double(a["footer"] ?? "") ?? m.footer
            sheet.pageMargins = m
        case "pageSetup":
            var p = PageSetup()
            p.orientation = a["orientation"].flatMap(PageSetup.Orientation.init(rawValue:)); p.paperSize = Int(a["paperSize"] ?? "")
            p.fitToWidth = Int(a["fitToWidth"] ?? ""); p.fitToHeight = Int(a["fitToHeight"] ?? ""); p.scale = Int(a["scale"] ?? "")
            p.firstPageNumber = Int(a["firstPageNumber"] ?? ""); p.usesFirstPageNumber = a["useFirstPageNumber"].map { $0 == "1" }
            sheet.pageSetup = p
            sheet.preserved.pageSetupRelationshipId = a["r:id"] ?? a.first { $0.key.hasSuffix(":id") }?.value
        case "headerFooter":
            sheet.headerFooter.differentOddEven = XMLBool.isTrue(a["differentOddEven"])
            sheet.headerFooter.differentFirst = XMLBool.isTrue(a["differentFirst"])
            sheet.headerFooter.scaleWithDoc = XMLBool.isNotFalse(a["scaleWithDoc"])
            sheet.headerFooter.alignWithMargins = XMLBool.isNotFalse(a["alignWithMargins"])
        case "oddHeader", "oddFooter", "evenHeader", "evenFooter", "firstHeader", "firstFooter":
            headerFooterPart = name; headerFooterText = ""
        case "brk":
            guard let id = Int(a["id"] ?? ""), id > 0 else { return }
            if breakAxis == "rowBreaks" { sheet.rowBreaks.append(id) } else if breakAxis == "colBreaks" { sheet.columnBreaks.append(id) }
        case "rowBreaks", "colBreaks": breakAxis = name
        default: break
        }
    }

    func text(_ s: String) {
        if inV { vText += s } else if inF { fText += s }
        else if inT, skipDepth == 0 { if isPhonetic.inRPh { isPhonetic.runText += s } else if inR { runText += s } else { isText += s } }
        else if cfFormula { cfFormulaText += s }
        else if cfExtensionField { cfExtensionText += s }
        else if validationFormula != nil { validationFormulaText += s }
        else if headerFooterPart != nil { headerFooterText += s }
    }

    func end(_ name: String) {
        depth -= 1
        if skipDepth > 0 { skipDepth -= 1; return }
        switch name {
        case "v": inV = false
        case "f": inF = false
        case "t": inT = false
        case "rPh" where inIS: isPhonetic.endRPh()
        case "rPr" where inIS: inRPr = false
        case "r" where inIS: isRuns.append(TextRun(runText, font: runFont?.font)); inR = false
        case "is": inIS = false
        case "c":
            guard let ref = cellRef else { return }
            if let budget {
                if allowance == 0 { allowance = budget.take() }
                guard allowance > 0 else { stoppedAtCellLimit = true; cellRef = nil; fail(.invalidWorkbook("the cell limit was reached")); return }
                allowance -= 1
            }
            var cell = pendingCell
            pendingPhonetic = nil
            cell.value = value(at: ref)
            if let pendingPhonetic { cell.phonetic = pendingPhonetic }
            sheet.table.store(cell, at: ref)
            cellRef = nil
        case "oddHeader", "oddFooter", "evenHeader", "evenFooter", "firstHeader", "firstFooter":
            switch name {
            case "oddHeader": sheet.headerFooter.oddHeader = headerFooterText
            case "oddFooter": sheet.headerFooter.oddFooter = headerFooterText
            case "evenHeader": sheet.headerFooter.evenHeader = headerFooterText
            case "evenFooter": sheet.headerFooter.evenFooter = headerFooterText
            case "firstHeader": sheet.headerFooter.firstHeader = headerFooterText
            default: sheet.headerFooter.firstFooter = headerFooterText
            }
            headerFooterPart = nil; headerFooterText = ""
        case "rowBreaks", "colBreaks": breakAxis = nil
        case "scenario": if let sc = scenario { sheet.scenarios.append(sc) }; scenario = nil
        case "formula" where cfFormula: cfRule?.formulas.append(cfFormulaText); cfFormula = false
        case "id" where cfExtensionField: cfRule?.extensionID = cfExtensionText.trimmingCharacters(in: .whitespacesAndNewlines); cfExtensionField = false
        case "extLst" where inCfExtension:
            inCfExtension = false
            if cfRule?.extensionID == nil { unmodelledConditional = true }   // an extension that is not the x14 rule id
        case "cfRule":
            guard var rule = cfRule else { return }
            switch rule.kind {
            case .colorScale: rule.colorScale = ColorScale(values: cfValues, colors: cfColors)
            case .dataBar:
                var bar = cfDataBar ?? DataBar(color: .black)
                bar.minimum = cfValues.first ?? .min
                bar.maximum = cfValues.count > 1 ? cfValues[1] : .max
                bar.color = cfColors.first ?? .black
                rule.dataBar = bar
            case .iconSet:
                var icons = cfIconSet ?? IconSet(name: "3TrafficLights1", values: [])
                icons.values = cfValues
                rule.iconSet = icons
            default: break
            }
            conditional?.rules.append(rule)
            cfRule = nil
        case "conditionalFormatting":
            if let block = conditional, !unmodelledConditional { sheet.conditionalFormatting.append(block) }
            conditional = nil
        case "formula1", "formula2":
            if validationFormula == 1 { validation?.formula1 = validationFormulaText }
            else if validationFormula == 2 { validation?.formula2 = validationFormulaText }
            validationFormula = nil
        case "dataValidation":
            if let dv = validation { sheet.dataValidations.append(dv) }
            validation = nil
        case "filterColumn": if let c = filterColumn { sheet.filterColumns.append(c) }; filterColumn = nil
        case "sortState": inSortState = false
        case "sheetData":
            if let open = cellRef, takeFromCellBudget() { sheet.table.store(pendingCell, at: open); cellRef = nil }   // a last <c> never closed
            if !sheet.table.cells.isEmpty { sheet.table.nextAppendRow = sheet.table.rowCount + 1 }   // cells, not trailing empty rows, decide where `append` continues
        case "mergeCells": for r in sheet.table.merges { sheet.table.cleanMergedRange(r) }   // openpyxl `bind_merged_cells`
        default: break
        }
    }

    /// Filter material the model does not carry: the `<extLst>` extensions Excel writes for filters that outgrew
    /// the original schema. A file that uses one keeps its `<autoFilter>` verbatim; everything else is regenerated
    /// from `Sheet.filterColumns` / `sortState`.
    static let unmodelledFilters = ["extLst"]

    /// Attributes of `<dataValidation>` the model carries. One outside this set (a vendor extension) means the
    /// block cannot be regenerated faithfully, so it is kept verbatim instead.
    static let knownValidationAttributes: Set<String> = ["type", "errorStyle", "imeMode", "operator", "allowBlank",
        "showDropDown", "showInputMessage", "showErrorMessage", "errorTitle", "error", "promptTitle", "prompt", "sqref"]

    func captured(_ fragment: XMLFragment) {
        switch fragment.element {
        case "autoFilter":
            // a bare ref, or conditions the model now carries, are regenerated; the exotic kinds are not
            guard SheetParser.unmodelledFilters.contains(where: { fragment.xml.contains("<" + $0) }) else { return }
            sheet.hasUnmodelledFilters = true
        case "conditionalFormatting":
            // regenerated from `sheet.conditionalFormatting` unless a rule said something the model cannot
            guard unmodelledConditional else { return }
            sheet.hasUnmodelledConditionalFormats = true
        case "dataValidations":
            // regenerated from `sheet.dataValidations` unless a rule said something the model cannot (spec B.13)
            guard unmodelledValidation else { return }
            sheet.hasUnmodelledValidations = true
            sheet.dataValidations = []                 // the fragment is authoritative; the model must not double it
        case "tableParts":
            depth -= 1
            return                                    // regenerated from `sheet.structuredTables`
        default:
            depth -= 1
        }
        sheet.preserved.fragments.append(fragment)
    }

    /// "23" → 23, "1.048573e6" → 1048573; nil for non-integral values and for anything past the sheet's last row
    /// (a bare `Int(d)` on "1e300" would trap — malformed input must never take the process down, spec §12).
    static func rowNumber(_ text: String) -> Int? {
        if let i = Int(text) { return i >= 1 && i <= CellRef.maxRow ? i : nil }
        guard let d = Double(text), d == d.rounded(), d >= 1, d <= Double(CellRef.maxRow) else { return nil }
        return Int(d)
    }

    private func value(at ref: CellRef) -> CellValue? {
        let cached = cachedValue()
        if dataOnly { return cached }
        if !fText.isEmpty {
            let expr = FormulaExpr.parse(fText, dialect: .xlsx)
            if formulaType == "shared", let si = sharedFormulaIndex { sharedFormulas[si] = (expr, ref) }
            if formulaType == "array", let r = formulaRef, let range = CellRange(r) { sheet.table.arrayFormulas[ref] = range }
            return .formula(expr, cached: cached)
        }
        if formulaType == "shared", let si = sharedFormulaIndex, let (master, origin) = sharedFormulas[si] {
            // a follower of a shared formula: the master's formula translated by the offset (what Excel shows)
            return .formula(Self.translated(master, rows: ref.row - origin.row, columns: ref.column - origin.column), cached: cached)
        }
        return cached
    }

    /// Moves every relative reference by the offset, sheet-qualified cells and whole rows or columns included (spec
    /// B.115). A reference pushed off the sheet becomes `#REF!`, and so does a range with such an endpoint (B.3).
    static func translated(_ formula: FormulaExpr, rows dr: Int, columns dc: Int) -> FormulaExpr {
        formula.mapped { e in
            switch e {
            case .ref(let r, let s, let ar, let ac):
                let row = ar ? r.row : r.row + dr, column = ac ? r.column : r.column + dc
                guard (1...CellRef.maxRow).contains(row), (1...CellRef.maxColumn).contains(column) else { return .error("#REF!") }
                return .ref(CellRef(row: row, column: column), sheet: s, absRow: ar, absCol: ac)
            case .row(let r, let s, let a):
                let row = a ? r : r + dr
                return (1...CellRef.maxRow).contains(row) ? .row(row, sheet: s, abs: a) : .error("#REF!")
            case .column(let c, let s, let a):
                let column = a ? c : c + dc
                return (1...CellRef.maxColumn).contains(column) ? .column(column, sheet: s, abs: a) : .error("#REF!")
            case .range(.error, _), .range(_, .error): return .error("#REF!")
            default: return e
            }
        }
    }

    private func cachedValue() -> CellValue? {
        switch cellType {
        case "s":
            guard let i = Int(XML.needsTrimming(vText) ? vText.trimmingCharacters(in: .whitespaces) : vText), sst.indices.contains(i) else { return nil }
            if phonetics.indices.contains(i) { pendingPhonetic = phonetics[i] }
            return sst[i]
        case "inlineStr":
            pendingPhonetic = isPhonetic.phonetic(fonts: styles.fonts)
            if isHasRuns { return isRuns.contains { $0.font != nil } ? .richText(isRuns) : .text(isRuns.map(\.text).joined()) }
            return .text(isText)
        case "str": return .text(vText)
        case "b": return .bool((XML.needsTrimming(vText) ? vText.trimmingCharacters(in: .whitespaces) : vText) == "1")
        case "e": return .error(vText)
        case "d": return CellValue(iso8601: vText)
        default:
            let raw = XML.needsTrimming(vText) ? vText.trimmingCharacters(in: .whitespacesAndNewlines) : vText
            guard !raw.isEmpty else { return nil }
            let kind = styles.numericKind(cellStyle)
            // Int accepts only an optional sign and digits — no ".", "e" or "E" — and whatever it accepts Double does
            // too, so trying it first under a plain format gives the answer the Double-then-Int order gave
            if kind == .plain, let i = Int(raw) { return .integer(i) }
            guard let d = Double(raw) else { return nil }
            switch kind {
            case .duration: return Duration(serialDays: d).map { .duration($0) }
            case .date: return CellValue(serial: d, epoch: epoch)
            case .plain: break
            }
            return .number(Decimal(string: raw, locale: nil).flatMap { $0.isNaN ? nil : $0 } ?? Decimal(d))
        }
    }
}

final class CorePropertiesParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    var props = DocumentProperties()
    private var buf = ""
    func start(_ name: String, _ a: [String: String]) { buf = "" }
    func text(_ s: String) { buf += s }
    func end(_ name: String) {
        let f = ISO8601DateFormatter()
        switch name {
        case "creator": props.creator = buf
        case "lastModifiedBy": props.lastModifiedBy = buf
        case "title": props.title = buf
        case "subject": props.subject = buf
        case "description": props.description = buf
        case "keywords": props.keywords = buf
        case "category": props.category = buf
        case "contentStatus": props.contentStatus = buf
        case "identifier": props.identifier = buf
        case "language": props.language = buf
        case "version": props.version = buf
        case "revision": props.revision = buf
        case "created": props.created = f.date(from: buf.trimmingCharacters(in: .whitespacesAndNewlines))
        case "modified": props.modified = f.date(from: buf.trimmingCharacters(in: .whitespacesAndNewlines))
        case "lastPrinted": props.lastPrinted = f.date(from: buf.trimmingCharacters(in: .whitespacesAndNewlines))
        default: break
        }
    }
}

/// docProps/app.xml — only the generating application is of interest.
final class AppPropertiesParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    var application: String?
    var version: String?
    private var buf = ""
    func start(_ name: String, _ a: [String: String]) { buf = "" }
    func text(_ s: String) { buf += s }
    func end(_ name: String) {
        switch name {
        case "Application": application = buf.trimmingCharacters(in: .whitespacesAndNewlines)
        case "AppVersion": version = buf.trimmingCharacters(in: .whitespacesAndNewlines)
        default: break
        }
    }
}


/// xl/tables/tableN.xml → an `StructuredTable`. Attributes and children the model does not carry are kept verbatim.
final class TablePartParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    static let knownAttributes: Set<String> = ["id", "name", "displayName", "ref", "headerRowCount", "totalsRowCount",
                                               "totalsRowShown", "comment", "tableType"]
    static let knownChildren: Set<String> = ["autoFilter", "tableColumns", "tableStyleInfo"]
    var table: StructuredTable?
    /// A `totalsRowFunction` outside the schema's list, with its column: reported by the reader, never guessed at.
    var unknownTotalsRowFunctions: [(column: String, value: String)] = []
    private var depth = 0
    private var filterColumn: FilterColumn?
    private var column: StructuredTableColumn?
    private var inFormula: String?
    private var formulaText = ""

    func start(_ name: String, _ a: [String: String]) {
        depth += 1
        if depth == 1 {
            guard let ref = a["ref"].flatMap(CellRange.init) else { return }
            let display = a["displayName"] ?? a["name"] ?? "Table"
            var t = StructuredTable(name: a["name"] ?? display, ref: ref, displayName: display,
                               headerRowCount: Int(a["headerRowCount"] ?? "1") ?? 1,
                               totalsRowCount: Int(a["totalsRowCount"] ?? "0") ?? 0,
                               totalsRowShown: XMLBool.isTrue(a["totalsRowShown"]),
                               styleInfo: nil, autoFilter: nil, comment: a["comment"], tableType: a["tableType"])
            t.otherAttributes = a.filter { !TablePartParser.knownAttributes.contains($0.key) && !$0.key.hasPrefix("xmlns") }
            t.sourceID = Int(a["id"] ?? "")
            table = t
            return
        }
        if depth == 2, !TablePartParser.knownChildren.contains(name) { beginCapture(); return }
        switch name {
        case "autoFilter": table?.autoFilter = a["ref"].flatMap(CellRange.init)
        case "sortState" where depth == 3:
            if let range = a["ref"].flatMap(CellRange.init) {
                table?.autoFilterSortState = SortState(range: range, caseSensitive: XMLBool.isTrue(a["caseSensitive"]),
                                                       byColumn: XMLBool.isTrue(a["columnSort"]))
            }
        case "sortCondition" where depth == 4:
            if let range = a["ref"].flatMap(CellRange.init) {
                table?.autoFilterSortState?.conditions.append(SortCondition(range: range, descending: XMLBool.isTrue(a["descending"])))
            }
        case "filterColumn":
            filterColumn = FilterColumn(columnOffset: Int(a["colId"] ?? "") ?? 0, buttonHidden: XMLBool.isTrue(a["hiddenButton"]),
                                        buttonShown: XMLBool.isNotFalse(a["showButton"]))
        case "filters" where filterColumn != nil:
            filterColumn!.includesBlanks = XMLBool.isTrue(a["blank"]); filterColumn!.calendarType = a["calendarType"]
        case "filter" where filterColumn != nil: if let v = a["val"] { filterColumn!.values.append(v) }
        case "customFilters" where filterColumn != nil: filterColumn!.matchesAllConditions = XMLBool.isTrue(a["and"])
        case "customFilter" where filterColumn != nil:
            filterColumn!.conditions.append(FilterCondition(FilterCondition.Comparison(rawValue: a["operator"] ?? "equal") ?? .equal, a["val"] ?? ""))
        case "top10" where filterColumn != nil:
            filterColumn!.rank = RankFilter(count: Double(a["val"] ?? "") ?? 10, top: XMLBool.isNotFalse(a["top"]),
                                              percent: XMLBool.isTrue(a["percent"]), boundary: Double(a["filterVal"] ?? ""))
        case "tableColumn":
            let function = a["totalsRowFunction"].flatMap(StructuredTableColumn.TotalsRowFunction.init(rawValue:))
            column = StructuredTableColumn(id: Int(a["id"] ?? "0") ?? 0, name: OOXMLEscape.unescape(a["name"] ?? ""),
                                      totalsRowLabel: a["totalsRowLabel"], totalsRowFunction: function)
            if let raw = a["totalsRowFunction"], raw != "none", function == nil {
                unknownTotalsRowFunctions.append((column: column!.name, value: raw))
            }
        case "calculatedColumnFormula", "totalsRowFormula": inFormula = name; formulaText = ""
        case "tableStyleInfo":
            table?.styleInfo = TableStyleInfo(name: a["name"], showsFirstColumn: XMLBool.isTrue(a["showFirstColumn"]),
                                              showsLastColumn: XMLBool.isTrue(a["showLastColumn"]),
                                              showsRowStripes: XMLBool.isTrue(a["showRowStripes"]),
                                              showsColumnStripes: XMLBool.isTrue(a["showColumnStripes"]))
        default: break
        }
    }
    func text(_ s: String) { if inFormula != nil { formulaText += s } }
    func end(_ name: String) {
        depth -= 1
        switch name {
        case "calculatedColumnFormula": column?.calculatedColumnFormula = formulaText; inFormula = nil
        case "totalsRowFormula": column?.totalsRowFormula = formulaText; inFormula = nil
        case "tableColumn": if let c = column { table?.columns.append(c) }; column = nil
        case "filterColumn": if let c = filterColumn { table?.filterColumns.append(c) }; filterColumn = nil
        default: break
        }
    }
    func captured(_ fragment: XMLFragment) { depth -= 1; table?.fragments.append(fragment) }
}

/// docProps/custom.xml → the workbook's free-form properties. The value's type is the name of the `vt:` element
/// holding it; a `linkTarget` attribute means there is no stored value at all.
final class CustomPropertiesParser: SAXHandler {
    var driver: SAXDriver?
    var rootAttributes: [String: String] = [:]
    var properties = CustomDocumentProperties()
    private var name: String?
    private var linkTarget: String?
    private var valueElement: String?
    private var buf = ""

    func start(_ n: String, _ a: [String: String]) {
        if n == "property" { name = a["name"]; linkTarget = a["linkTarget"]; valueElement = nil; buf = ""; return }
        guard name != nil else { return }
        valueElement = n
        buf = ""
    }
    func text(_ s: String) { if valueElement != nil { buf += s } }
    func end(_ n: String) {
        // the value element closes before `</property>` does; its name is what says how to read `buf`, so it is
        // kept until the property itself ends
        guard n == "property", let name, !name.isEmpty else { return }
        defer { self.name = nil; linkTarget = nil; valueElement = nil }
        if let target = linkTarget, !target.isEmpty { properties[name] = .link(target); return }
        let raw = buf.trimmingCharacters(in: .whitespacesAndNewlines)
        switch valueElement {
        case "i1", "i2", "i4", "i8", "int", "ui1", "ui2", "ui4", "ui8", "uint":
            properties[name] = Int(raw).map { .integer($0) } ?? .text(raw)
        case "r4", "r8", "decimal": properties[name] = Double(raw).map { .number($0) } ?? .text(raw)
        case "bool": properties[name] = .bool(raw == "1" || raw.lowercased() == "true")
        case "filetime", "date":
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let parsed = f.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
            properties[name] = parsed.map { .date($0) } ?? .text(raw)
        case nil: break                                   // <property/> with no value element at all
        default: properties[name] = .text(raw)            // lpwstr, lpstr, bstr, clsid, …
        }
    }
}

/// xsd:boolean: "1" / "true" are true, "0" / "false" are false (LibreOffice writes the words, Excel the digits).
enum XMLBool {
    static func isTrue(_ v: String?) -> Bool { v == "1" || v == "true" }
    static func isNotFalse(_ v: String?) -> Bool { v != "0" && v != "false" }
}
