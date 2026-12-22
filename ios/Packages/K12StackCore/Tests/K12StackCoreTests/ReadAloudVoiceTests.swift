import XCTest
@testable import K12StackCore

final class ReadAloudVoiceTests: XCTestCase {
    private let voices: [ReadAloudVoice.Option] = [
        .init(id: "compact.samantha", name: "Samantha", language: "en-US", quality: .basic),
        .init(id: "enhanced.daniel", name: "Daniel", language: "en-GB", quality: .enhanced),
        .init(id: "premium.zoe", name: "Zoe", language: "en-US", quality: .premium),
        .init(id: "premium.ava", name: "Ava", language: "en-US", quality: .premium),
        .init(id: "premium.serena", name: "Serena", language: "en-GB", quality: .premium),
        .init(id: "novelty.bells", name: "Bells", language: "en-US", quality: .premium, special: true),
        .init(id: "compact.monica", name: "Mónica", language: "es-ES", quality: .basic),
        .init(id: "enhanced.paulina", name: "Paulina", language: "es-MX", quality: .enhanced),
    ]

    func testTheMostNaturalVoiceForTheLanguageComesFirst() {
        let order = ReadAloudVoice.choices(for: "en-US", among: voices).map(\.id)
        XCTAssertEqual(order, ["premium.ava", "premium.zoe", "premium.serena", "enhanced.daniel", "compact.samantha"])
        XCTAssertEqual(ReadAloudVoice.best(for: "en-US", among: voices)?.id, "premium.ava")
    }

    func testANoveltyOrPersonalVoiceIsNeverPickedOnItsOwn() {
        XCTAssertFalse(ReadAloudVoice.choices(for: "en-US", among: voices).contains { $0.id == "novelty.bells" })
    }

    func testSpanishReadsWithASpanishVoice() {
        XCTAssertEqual(ReadAloudVoice.best(for: "es-MX", among: voices)?.id, "enhanced.paulina")
        XCTAssertEqual(ReadAloudVoice.choices(for: "es-MX", among: voices).map(\.id), ["enhanced.paulina", "compact.monica"])
    }

    func testAPickedVoiceIsUsedWhileItIsInstalledAndReadsTheLanguage() {
        XCTAssertEqual(ReadAloudVoice.voice(for: .voice("enhanced.daniel"), locale: "en-US", among: voices)?.id, "enhanced.daniel")
        // Deleted from the phone, or a Spanish voice for English: the best one reads instead.
        XCTAssertEqual(ReadAloudVoice.voice(for: .voice("gone"), locale: "en-US", among: voices)?.id, "premium.ava")
        XCTAssertEqual(ReadAloudVoice.voice(for: .voice("enhanced.paulina"), locale: "en-US", among: voices)?.id, "premium.ava")
        XCTAssertEqual(ReadAloudVoice.voice(for: .automatic, locale: "en-US", among: voices)?.id, "premium.ava")
        XCTAssertNil(ReadAloudVoice.voice(for: .automatic, locale: "fr-FR", among: voices))
    }

    func testSettingsSaysHowToGetABetterVoiceOnlyWhenNeeded() {
        XCTAssertFalse(ReadAloudVoice.onlyBasic(for: "en-US", among: voices))
        let basic = voices.filter { $0.quality == .basic }
        XCTAssertTrue(ReadAloudVoice.onlyBasic(for: "en-US", among: basic))
        XCTAssertTrue(ReadAloudVoice.onlyBasic(for: "fr-FR", among: voices))
        XCTAssertTrue(ReadAloudVoice.downloadHelp.contains("Spoken Content"))
    }

    func testTheChoiceIsKeptAsText() {
        XCTAssertEqual(ReadAloudVoice.Choice(stored: nil), .automatic)
        XCTAssertEqual(ReadAloudVoice.Choice(stored: "spoken-content"), .spokenContent)
        XCTAssertEqual(ReadAloudVoice.Choice(stored: "premium.ava"), .voice("premium.ava"))
        for choice in [ReadAloudVoice.Choice.automatic, .spokenContent, .voice("x")] {
            XCTAssertEqual(ReadAloudVoice.Choice(stored: choice.stored), choice)
        }
        XCTAssertEqual(voices[2].label, "Zoe (Premium)")
        XCTAssertEqual(voices[1].label, "Daniel (Enhanced)")
        XCTAssertEqual(voices[0].label, "Samantha")
    }
}
