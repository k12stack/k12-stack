import Foundation
import K12StackCore

/// The app's own words, in the language the person picked (0597): a line this app builds, or the server's reason for a no. The
/// words written straight into a screen come from Localizable.xcstrings instead. What a person wrote never goes through here.
func schoolWords(_ words: String) -> String {
    LocalSettings.language == .spanish ? SchoolSpanish.say(words) : words
}

/// A screen the server describes, in Spanish when it is one that has it: a student's, a family's, a district's public pages and a
/// teacher's classes.
func schoolScreen(_ answer: JSONValue, stack: String) -> JSONValue {
    guard LocalSettings.language == .spanish, FamilyApp.Kind(rawValue: stack) != nil || stack == "portal" || stack == "learning" else { return answer }
    return SchoolSpanish.screen(answer, staff: stack == "learning")
}

/// The same for a teacher's or a leader's own forms, from the list staff read: a campus is "plantel" there.
func staffWords(_ words: String) -> String {
    LocalSettings.language == .spanish ? SchoolSpanish.sayToStaff(words) : words
}
