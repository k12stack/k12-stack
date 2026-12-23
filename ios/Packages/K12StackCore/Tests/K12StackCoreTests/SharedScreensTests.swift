import Foundation
import XCTest
@testable import K12StackCore

/// The screens every stack shares (0278): settings shown and parsed as the website does, sheets read as the website
/// reads them, and the safety setup's fields in the server's own words.
final class SharedScreensTests: XCTestCase {
    // MARK: Settings

    func testEachSettingGetsTheWebsitesControl() throws {
        let reply = try JSONValue.parse(Data("""
        {"allowed": true, "settings": [
          {"key": "a", "label": "Auto-assign", "category": "Facilities", "value": true, "value_type": "boolean", "owner": "Director or chief of Maintenance", "why_not": null},
          {"key": "b", "label": "Days to close", "category": "Facilities", "value": 30, "value_type": "number", "min": 1, "max": 90, "owner": "System Architect", "why_not": "You can't change this."},
          {"key": "c", "label": "Priority", "category": "Facilities", "value": "High", "value_type": "text", "options": ["High", "Low"]},
          {"key": "d", "label": "Trades", "category": "Facilities", "value": ["HVAC", "Plumbing"], "value_type": "list"},
          {"key": "e", "label": "Sub pay", "category": "Energy", "value": {"Teacher": 120, "Aide": 90}, "value_type": "object"},
          {"key": "f", "label": "Rules", "category": "Energy", "value": {"x": "y"}, "value_type": "object"}
        ]}
        """.utf8))
        let all = StackSettings(json: reply)
        XCTAssertTrue(all.allowed)
        XCTAssertEqual(all.categories, ["Facilities", "Energy"])
        let s = Dictionary(uniqueKeysWithValues: all.settings.map { ($0.key, $0) })
        XCTAssertEqual(s["a"]?.kind, .yesNo)
        XCTAssertEqual(s["a"]?.shown, "Yes")
        XCTAssertTrue(s["a"]?.mayChange ?? false)
        XCTAssertEqual(s["b"]?.kind, .number)
        XCTAssertFalse(s["b"]?.mayChange ?? true, "the server's reason means the person may not change it")
        XCTAssertEqual(s["c"]?.kind, .choice(["High", "Low"]))
        XCTAssertEqual(s["d"]?.kind, .list)
        XCTAssertEqual(s["d"]?.editText, "HVAC\nPlumbing")
        XCTAssertEqual(s["e"]?.kind, .amounts(["Aide", "Teacher"]), "named amounts are a row per name, not JSON")
        XCTAssertEqual(s["f"]?.kind, .object)
    }

    func testAValueIsCheckedBeforeItGoes() throws {
        let days = StackSetting(key: "b", label: "Days", value: .number(30), kind: .number, min: 1, max: 90)
        XCTAssertEqual(try days.parse("45").get(), .number(45))
        XCTAssertEqual(days.parse("0"), .failure(SettingProblem("Enter at least 1.")))
        XCTAssertEqual(days.parse("91"), .failure(SettingProblem("Enter at most 90.")))
        XCTAssertEqual(days.parse("soon"), .failure(SettingProblem("Enter a number.")))
        let trades = StackSetting(key: "d", label: "Trades", value: .array([]), kind: .list)
        XCTAssertEqual(try trades.parse(" HVAC \n\nPlumbing\n").get(), .array([.string("HVAC"), .string("Plumbing")]))
        XCTAssertEqual(trades.parse("  "), .failure(SettingProblem("A list needs at least one item.")))
        let pay = StackSetting(key: "e", label: "Sub pay", value: .object([:]), kind: .amounts(["Aide", "Teacher"]))
        XCTAssertEqual(try pay.parse("", amounts: ["Aide": "90", "Teacher": "120"]).get(), .object(["Aide": .number(90), "Teacher": .number(120)]))
        XCTAssertEqual(pay.parse("", amounts: ["Aide": "90"]), .failure(SettingProblem("Enter an amount for each row.")))
        let rules = StackSetting(key: "f", label: "Rules", value: .object([:]), kind: .object)
        XCTAssertEqual(try rules.parse("{\"x\": \"y\"}").get(), .object(["x": .string("y")]))
        XCTAssertEqual(rules.parse("[1]"), .failure(SettingProblem("That isn't valid JSON. Enter an object, such as {\"a\": 1}.")),
                       "a list is not an object")
        XCTAssertEqual(StackSettings.saveArgs(key: "b", value: .number(45)), .object(["p_key": .string("b"), "p_value": .number(45)]))
    }

    // MARK: Bulk import

    func testASheetIsReadAsTheWebsiteReadsIt() throws {
        let text = "\u{FEFF}name,campus,,note\r\nRoof hatch, Riverbend ,x,\"Locked, checked\"\r\n\r\n\"Says \"\"hi\"\"\",Lakeview,,\"two\nlines\"\n"
        let rows = try CSV.rows(text)
        XCTAssertEqual(rows.count, 2, "a blank line is skipped")
        XCTAssertEqual(rows[0], ["name": "Roof hatch", "campus": "Riverbend", "note": "Locked, checked"], "a column with no name is dropped")
        XCTAssertEqual(rows[1]["name"], "Says \"hi\"")
        XCTAssertEqual(rows[1]["note"], "two\nlines")
        XCTAssertThrowsError(try CSV.rows("name,campus\n"))
        XCTAssertThrowsError(try CSV.rows(""))
    }

    func testAKindListsItsColumnsAndATemplate() throws {
        let reply = try JSONValue.parse(Data("""
        {"allowed": true, "kinds": [{"kind": "safety_doors", "title": "Doors", "description": "Exterior doors.", "who": "Safety staff",
          "columns": [{"name": "campus", "required": true, "type": "text", "help": "Campus code", "example": "RBE"},
                      {"name": "door", "required": true, "type": "text", "help": "", "example": "North, main"}]}]}
        """.utf8))
        let found = ImportKind.list(reply)
        XCTAssertNil(found.reason)
        let kind = try XCTUnwrap(found.kinds.first)
        XCTAssertEqual(kind.columns.map(\.name), ["campus", "door"])
        XCTAssertEqual(kind.template, "campus,door\nRBE,\"North, main\"\n")
        let args = kind.loadArgs(rows: [["campus": "RBE", "door": "N1"]], commit: false, filename: "doors.csv")
        XCTAssertEqual(args["p_kind"], .string("safety_doors"))
        XCTAssertEqual(args["p_commit"], .bool(false))
        XCTAssertEqual(args["p_rows"], .array([.object(["campus": .string("RBE"), "door": .string("N1")])]))
        XCTAssertEqual(ImportKind.list(.object(["allowed": .bool(false), "reason": .string("No.")])).reason, "No.")
    }

    func testLoadIsOfferedOnlyAfterACleanCheck() throws {
        let checked = ImportResult(json: try JSONValue.parse(Data("""
        {"status": "Checked", "rows": 2, "errors": 1, "results": [{"row": 1, "ok": true}, {"row": 2, "ok": false, "message": "No such campus."}]}
        """.utf8)))
        XCTAssertFalse(checked.mayLoad)
        XCTAssertEqual(checked.problems.map(\.message), ["No such campus."])
        let clean = ImportResult(json: .object(["status": .string("Checked"), "rows": .number(2), "errors": .number(0)]))
        XCTAssertTrue(clean.mayLoad)
        let loaded = ImportResult(json: .object(["status": .string("Committed"), "rows": .number(2), "errors": .number(0)]))
        XCTAssertFalse(loaded.mayLoad, "a loaded sheet is not loaded twice")
        XCTAssertTrue(loaded.committed)
    }

    func testALargeFileGoesInPartsAndItsProblemsComeBackAsASheet() throws {
        let rows = (1 ... 4500).map { ["asset_tag": "T\($0)"] }
        let parts = LargeFile.parts(id: "x", rows: rows)
        XCTAssertEqual(parts.map { $0["p_from"] }, [.number(1), .number(2001), .number(4001)])
        XCTAssertEqual(parts.map { $0["p_rows"]?.array?.count }, [2000, 2000, 500])
        let sheet = LargeFile.problemSheet(try JSONValue.parse(Data("""
        {"columns": [{"name": "asset_tag"}, {"name": "name"}],
         "rows": [{"row": 2, "message": "No location, yet", "data": {"asset_tag": "T2", "name": "=SUM(1)"}}]}
        """.utf8)))
        XCTAssertEqual(sheet, "asset_tag,name,problem\nT2,'=SUM(1),\"No location, yet\"\n")
        XCTAssertEqual(try CSV.rows(sheet), [["asset_tag": "T2", "name": "=SUM(1)"]], "a fixed sheet loads as it is")
        let files = LargeFile.list(try JSONValue.parse(Data("""
        [{"id": "a", "kind": "devices", "title": "Devices", "filename": "d.csv", "mine": true, "by": "Dana Reyes", "total": 9000,
          "loaded": 4000, "skipped": 1, "problems": 3, "status": "Loading", "open": true}]
        """.utf8)))
        XCTAssertEqual(files.first?.left, 4996)
        XCTAssertEqual(files.first?.open, true)
    }

    // MARK: Safety setup

    func testACampusProfileGoesInTheServersWords() {
        let fields = SafetySetup.Campus.fields(inUse: true, nearRail: nil, pollingPlace: false, fireDrills: " 3 ",
                                               fireAuthority: " Sugar Land Fire ", note: "")
        XCTAssertEqual(fields, .object(["in_use": .string("Yes"), "near_rail": .string(""), "polling_place": .string("No"),
                                        "fire_drills_per_semester": .string("3"), "fire_authority": .string("Sugar Land Fire"),
                                        "note": .string("")]))
        XCTAssertFalse(SafetySetup.Campuses(json: .null).shown, "a role without campus profiles sees the plain sentence")
        let args = SafetySetup.grantArgs(person: "p1", kind: "Reunification roster", campus: nil, reason: " Drill lead ", endsOn: "2027-06-01")
        XCTAssertEqual(args["p_campus"], .null, "no campus means every campus")
        XCTAssertEqual(args["p_reason"], .string("Drill lead"))
    }
}
