import XCTest
@testable import K12StackCore

/// Where my pay goes (0606, 0610): what is on file, in words, and what a new number sends.
final class MyNumbersTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testTheCardShowsOnlyWhereFullNumbersAreOn() {
        XCTAssertFalse(MyNumbers(json: json(#"{"allowed": true, "mode": "off", "numbers": []}"#)).shows)
        XCTAssertFalse(MyNumbers(json: json("{}")).shows)
        XCTAssertTrue(MyNumbers(json: json(#"{"allowed": true, "mode": "made-up", "numbers": []}"#)).shows)
    }

    func testMyW2YearsMakeAPaperForMeOnly() {
        let mine = MyW2s(json: json(#"{"allowed": true, "years": [{"year": 2027, "corrected": true}, {"year": 2026, "corrected": false}]}"#))
        XCTAssertEqual(mine.years.map(\.label), ["2027 W-2, corrected", "2026 W-2"])
        XCTAssertEqual(mine.years.last?.action.paper, PlanningPublicScreens.PaperCall(call: .w2_paper, args: ["p_person": .null, "p_year": .number(2026)]))
        XCTAssertTrue(MyW2s(json: json(#"{"allowed": false}"#)).years.isEmpty)
        XCTAssertEqual(MyW2s(json: json(#"{"allowed": true, "stop": "Full numbers are off here.", "years": []}"#)).none, "Full numbers are off here.")
    }

    func testTheOneWaitingToBeVerifiedIsTheOneSaid() {
        let m = MyNumbers(json: json(#"""
        {"allowed": true, "mode": "made-up", "numbers": [
          {"kind": "bank", "last4": "1111", "status": "Verified", "bank": "Old Bank", "account_type": "checking"},
          {"kind": "bank", "last4": "2222", "status": "Entered", "bank": "New Bank", "account_type": "savings"},
          {"kind": "tax", "last4": "0296", "status": "Verified"}]}
        """#))
        XCTAssertEqual(m.words(.bank), "New Bank, savings, ending 2222. Payroll still has to confirm it with you.")
        XCTAssertEqual(m.words(.tax), "Ending 0296")
        XCTAssertEqual(m.words(.facts), "Not entered")
        XCTAssertEqual(MyNumbers(json: json(#"{"allowed": true, "mode": "real", "numbers": []}"#)).words(.bank), "Paid by check. Add an account to be paid by deposit.")
    }

    func testOnlyWhatWasFilledInIsSent() {
        XCTAssertFalse(MyNumbers.ready(.tax, ["number": " "]))
        XCTAssertTrue(MyNumbers.ready(.tax, ["number": "666120296"]))
        XCTAssertEqual(MyNumbers.args(.tax, ["number": " 666120296 ", "other": "x"]), json(#"{"p_kind": "tax", "p_data": {"number": "666120296"}}"#))
        XCTAssertFalse(MyNumbers.ready(.facts, ["first": "Ana"]))
    }
}
