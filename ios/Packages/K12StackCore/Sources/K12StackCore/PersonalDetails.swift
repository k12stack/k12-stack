import Foundation

// Likely personal details in a record's words, for a person to look at before it is released (Public Information ›
// Release, 0371). The patterns and the names are the shared outbound filter's own (supabase/functions/_shared/outbound.js), as the website's
// marker uses them (app/pii-find.js); app/tests/ios.test.mjs fails when they differ. They run on the phone: no word of the
// record is sent anywhere. A match is a suggestion. It decides nothing, and it misses things: a name with an uncommon first name
// and no title, a name on its own, anything in a picture.

public enum PersonalDetails {
    public struct Match: Sendable, Equatable {
        public var kind: String
        /// Where it is in the text, in UTF-16 units, as PDFKit counts.
        public var range: NSRange
    }

    struct Rule: Sendable { var kind: String; var pattern: String?; var anyCase: Bool }

    /// In the filter's own order. A rule with no pattern is a common first name followed by a capitalized word.
    static let rules: [Rule] = [
        Rule(kind: "email", pattern: ##"\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b"##, anyCase: true),
        Rule(kind: "card_number", pattern: ##"\b(?:\d[ -]?){13,19}\b"##, anyCase: false),
        Rule(kind: "ssn", pattern: ##"\b(?:ssn|social security(?: number| no\.?)?)\s*[:#]?\s*\d{3}[- ]?\d{2}[- ]?\d{4}\b|\b\d{3}-\d{2}-\d{4}\b"##, anyCase: true),
        Rule(kind: "phone", pattern: ##"(?:\+?1[\s.-]?)?(?:\(\d{3}\)\s?|\b\d{3}[\s.-])\d{3}[\s.-]\d{4}\b"##, anyCase: false),
        Rule(kind: "birth_date", pattern: ##"\b(?:dob|d\.o\.b\.|date of birth|birth ?date|born(?: on)?)\s*[:#-]?\s*(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|[A-Z][a-z]+\.? \d{1,2},? \d{4})"##, anyCase: true),
        Rule(kind: "id_number", pattern: ##"\b(?:(?:student|employee|staff|peims|tsds|unique|medicaid|patient|badge)\s*(?:id|#|no\.?|number)|id)\s*[:#]?\s*[A-Z]?-?\d[A-Z0-9-]{3,}\b"##, anyCase: true),
        Rule(kind: "long_number", pattern: ##"\b\d{6,}\b"##, anyCase: false),
        Rule(kind: "street_address", pattern: ##"\b\d{1,6}\s+(?:[NSEW]\.?\s+)?(?:[A-Z][A-Za-z']+\s+){1,3}(?:St|Street|Ave|Avenue|Rd|Road|Dr|Drive|Ln|Lane|Blvd|Boulevard|Ct|Court|Way|Pkwy|Parkway|Cir|Circle|Trl|Trail|Hwy|Highway)\b\.?(?:,?\s*(?:Apt|Unit|#)\s*\w+)?"##, anyCase: false),
        Rule(kind: "name", pattern: ##"\b(?:Mr|Mrs|Ms|Mx|Miss|Dr|Coach|Principal|Officer)\.?\s+[A-Z][A-Za-z'\-]+(?:\s+[A-Z][A-Za-z'\-]+)?"##, anyCase: false),
        Rule(kind: "name", pattern: ##"\b(?:[Ss]tudents?|[Cc]hild|[Kk]id|[Pp]upil)\s+(?:named\s+)?[A-Z][a-z'\-]+(?:\s+[A-Z][a-z'\-]+)?"##, anyCase: false),
        Rule(kind: "name", pattern: nil, anyCase: false),
    ]

    static let givenThenName = ##"\b([A-Z][a-z]+)\s+((?:[A-Z][a-z]*['\-]?)?[A-Z][a-z'\-]+|[A-Z]\.)(?![\w'])"##
    static let moreOfTheName = ##"^\s+(?:(?:[Dd]e|[Dd]el|[Ll]a|[Ll]as|[Ll]os|[Vv]an|[Vv]on|[Dd]er|[Dd]a|[Dd]i|[Dd]u|[Ll]e|bin|al|el)\s+)*([A-Z][a-z'\-]+)(?![\w'])"##

    /// What a kind is called on the screen.
    public static func label(_ kind: String) -> String {
        switch kind {
        case "email": return "Email address"
        case "card_number": return "Card or account number"
        case "ssn": return "Social Security number"
        case "phone": return "Phone number"
        case "birth_date": return "Birth date"
        case "id_number": return "ID number"
        case "long_number": return "Long number"
        case "street_address": return "Street address"
        case "name": return "Name"
        default: return "Words you looked for"
        }
    }

    /// Every likely detail in one line of text, in order, with no two on the same letters.
    public static func find(_ text: String) -> [Match] {
        let ns = text as NSString
        let whole = NSRange(location: 0, length: ns.length)
        var hits: [Match] = []
        func keep(_ kind: String, _ range: NSRange) {
            guard range.length > 0, !hits.contains(where: { NSIntersectionRange($0.range, range).length > 0 }) else { return }
            hits.append(Match(kind: kind, range: range))
        }
        for rule in rules {
            if let pattern = rule.pattern {
                guard let regex = try? NSRegularExpression(pattern: pattern, options: rule.anyCase ? [.caseInsensitive] : []) else { continue }
                for match in regex.matches(in: text, options: [], range: whole) { keep(rule.kind, match.range) }
            } else {
                for range in names(in: ns) { keep(rule.kind, range) }
            }
        }
        return hits.sorted { $0.range.location < $1.range.location }
    }

    /// The same, line by line: a detail is never read across two lines.
    public static func findInLines(_ text: String) -> [Match] {
        var out: [Match] = []
        var start = 0
        for line in text.components(separatedBy: "\n") {
            for match in find(line) {
                out.append(Match(kind: match.kind, range: NSRange(location: match.range.location + start, length: match.range.length)))
            }
            start += (line as NSString).length + 1
        }
        return out
    }

    /// A common first name and what follows it, unless that word makes it a place ("Travis High").
    private static func names(in ns: NSString) -> [NSRange] {
        guard let start = try? NSRegularExpression(pattern: givenThenName), let more = try? NSRegularExpression(pattern: moreOfTheName) else { return [] }
        let text = ns as String
        var out: [NSRange] = []
        var at = 0
        while at < ns.length {
            guard let match = start.firstMatch(in: text, options: [.withTransparentBounds], range: NSRange(location: at, length: ns.length - at)) else { break }
            let first = ns.substring(with: match.range(at: 1)).lowercased()
            var last = ns.substring(with: match.range(at: 2)).lowercased()
            if last.hasSuffix(".") { last.removeLast() }
            if !given.contains(first) || places.contains(last) {
                at = match.range.location + match.range(at: 1).length
                continue
            }
            var end = match.range.location + match.range.length
            for _ in 0..<2 {
                guard end < ns.length,
                      let next = more.firstMatch(in: text, options: [.anchored], range: NSRange(location: end, length: ns.length - end)),
                      !places.contains(ns.substring(with: next.range(at: 1)).lowercased()) else { break }
                end = next.range.location + next.range.length
            }
            out.append(NSRange(location: match.range.location, length: end - match.range.location))
            at = end
        }
        return out
    }

    static let given: Set<String> = words("""
        aaliyah aaron abby abdul abel abigail abraham adam adan addison adela adrian adriana agustin ahmed aidan aiden
        aisha alan albert alberto alejandra alejandro alex alexa alexander alexandra alexis alfonso alfredo ali alice
        alicia alisha allison alma alondra alvaro alyssa amanda amber amelia amir amy ana andre andrea andres andrew
        angel angela angelica angelina anh ann anna anne annie anthony antonio ariana arianna armando arturo ashley
        aubrey audrey ava avery ayesha barbara beatriz benjamin bernardo beth betty bianca blake bobby brandon brayden
        brenda brendan brian briana brianna brittany brooke bryan caleb cameron camila carla carlos carmen carol
        carolina caroline cassandra catherine cecilia cesar charles charlotte chelsea cheryl chloe chris christian
        christina christine christopher cindy claire claudia cody colton connor courtney cristian cristina crystal
        cynthia daisy dakota damian daniel daniela danielle darius darnell david deborah debra denise dennis derek
        destiny devin diana diego dolores dominic donald donna dorothy duc dylan edgar eduardo edward efrain elena eli
        elias elijah elizabeth ella elsa emily emma emmanuel enrique eric erica erick erik erika ernesto esmeralda
        esteban estefania esther ethan eugene eva evan evelyn fatima federico felipe felix fernanda fernando francisco
        frank gabriel gabriela gabrielle gary genesis george gerardo gloria gonzalo gregory guadalupe guillermo gustavo
        hailey hannah harold hector heather helen hiba hugo huy ibrahim ignacio imani isaac isabel isabella isaiah
        ismael israel ivan jack jacob jacqueline jade jaime jake jamal james jamie jared jasmine jason javier jayden
        jeffrey jennifer jeremy jerry jesse jessica jesus jimena joanna joaquin joel johanna john jonathan jordan jorge
        jose joseph joshua josue juan juana judith julia julian juliana julie julio justin kaitlyn karen karina
        katherine kathleen kathryn kayla keisha keith kelly kenneth kevin khalid khanh kimberly kristen kyle laura
        lauren layla leah leonardo leslie liam lily linda lindsey linh lisa logan lorena lorenzo louis lucas lucia luis
        luz madeline madison maria mariana maribel marisol marissa marco marcos margaret mariah mario marisa martha
        martin mary mateo matthew maya megan melanie melissa mia michael michelle miguel minh mohamed mohammad mohammed
        monica morgan muhammad nadia nancy naomi natalia natalie nathan nathaniel nayeli nguyen nicholas nicole noah
        noemi nora norma nuno obinna ofelia olivia omar oscar pablo pamela patricia patrick paul paula pedro peter
        phuong priya rachel rafael ramiro ramon randy raquel raul raymond rebecca reggie ricardo richard roberto robert
        rocio rodrigo rogelio roger ronald rosa rosario ruben ryan sabrina samantha samuel sandra santiago sara sarah
        sean sebastian sergio shannon sharon shirley silvia sofia sophia stephanie stephen steven susan sydney tamara
        tanya taylor teresa thanh thomas timothy tina tomas tony trinh tuan tyler uriel valentina valeria vanessa
        veronica vicente victor victoria vincent vivian vu walter wendy william xavier ximena yadira yasmin yesenia
        yolanda yusuf zachary zainab zoe
        """)
    static let places: Set<String> = words("""
        academy annex apartments arena auditorium avenue blvd boulevard building bus cafeteria campus center centre
        chapel church city clinic college complex county court creek district dr drive early elementary elem field
        fieldhouse fund gym gymnasium hall high highway hospital house isd cisd jr junior lab lake lane library lodge
        middle mid natatorium office park parkway plaza pool primary rd road room school senior square st stadium
        station street tower trail unit university village way wing
        """)

    private static func words(_ list: String) -> Set<String> {
        Set(list.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))
    }
}
