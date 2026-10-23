import Foundation
import Testing
@testable import SheetCore
@testable import SheetXLSX
import SwiftSheets

/// Spec B.115: a shared formula's follower is the master moved by the follower's offset, every relative reference
/// included — not only unqualified cells — and a reference pushed off the sheet becomes `#REF!`.
@Suite struct SharedFormulaTests {
    /// One shared group: the master's text at `master`, the group spanning `span`, followers at `followers`.
    func sheet(master: String, at origin: String, span: String, followers: [String]) throws -> Sheet {
        let cells = [(origin, "<f t=\"shared\" si=\"0\" ref=\"\(span)\">\(master)</f>")] + followers.map { ($0, "<f t=\"shared\" si=\"0\"/>") }
        let rows = Dictionary(grouping: cells) { CellRef($0.0)!.row }.sorted { $0.key < $1.key }
            .map { row, cells in "<row r=\"\(row)\">" + cells.map { "<c r=\"\($0.0)\">\($0.1)</c>" }.joined() + "</row>" }
        let p = SheetParser(name: "Sheet", sst: [], styles: StylesParser(), epoch: .windows1900, dataOnly: false, rels: [])
        try p.run(Data("<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><sheetData>\(rows.joined())</sheetData></worksheet>".utf8), part: "sheet1.xml")
        return p.sheet
    }

    @Test func sheetQualifiedCellsMove() throws {
        let ws = try sheet(master: "Data!A1+'Q 1'!B$1+A1", at: "A1", span: "A1:B2", followers: ["B1", "A2"])
        #expect(ws["B1"]?.formula?.text == "=Data!B1+'Q 1'!C$1+B1")
        #expect(ws["A2"]?.formula?.text == "=Data!A2+'Q 1'!B$1+A2")
    }

    @Test func wholeColumnsAndRowsMove() throws {
        let ws = try sheet(master: "SUM(B:B)+SUM($B:B)+SUM(Data!B:B)+SUM(2:3)+SUM($2:3)", at: "A1", span: "A1:B2", followers: ["B1", "A2"])
        #expect(ws["B1"]?.formula?.text == "=SUM(C:C)+SUM($B:C)+SUM(Data!C:C)+SUM(2:3)+SUM($2:3)")
        #expect(ws["A2"]?.formula?.text == "=SUM(B:B)+SUM($B:B)+SUM(Data!B:B)+SUM(3:4)+SUM($2:4)")
    }

    @Test func absolutePartsAndNamesStay() throws {
        let ws = try sheet(master: "$A$1+A$1+$A1+Rate", at: "A1", span: "A1:B2", followers: ["B2"])
        #expect(ws["B2"]?.formula?.text == "=$A$1+B$1+$A2+Rate")
    }

    @Test func referencesPushedOffTheSheetBecomeRefErrors() throws {
        let rows = try sheet(master: "A1048576+SUM(A1048575:A1048576)+SUM(1048576:1048576)+A$1048576", at: "A1", span: "A1:A2", followers: ["A2"])
        #expect(rows["A2"]?.formula?.text == "=#REF!+SUM(#REF!)+SUM(#REF!)+A$1048576")
        let columns = try sheet(master: "XFD1+SUM(XFD:XFD)+Data!XFD1", at: "A1", span: "A1:B1", followers: ["B1"])
        #expect(columns["B1"]?.formula?.text == "=#REF!+SUM(#REF!)+#REF!")
    }

    @Test func translatedFollowersAreWrittenBack() throws {
        let data = MalformedInputTests.xlsx(worksheetBody: """
        <sheetData><row r="1"><c r="A1"><f t="shared" si="0" ref="A1:A2">Data!A1+SUM(B:B)</f></c></row>
        <row r="2"><c r="A2"><f t="shared" si="0"/></c></row></sheetData>
        """)
        let read = try Workbook(data: data)
        #expect(read.sheets[0]["A2"]?.formula?.text == "=Data!A2+SUM(B:B)")
        let reread = try Workbook(data: try read.write(as: .xlsx).data)
        #expect(reread.sheets[0]["A1"]?.formula?.text == "=Data!A1+SUM(B:B)")
        #expect(reread.sheets[0]["A2"]?.formula?.text == "=Data!A2+SUM(B:B)")
    }
}
