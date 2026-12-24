import CryptoKit
import Foundation
import K12StackCore
import Observation
import UIKit

/// Where class work kept for a time without a signal lives (0680): files in the app's own folder that only open while the phone is
/// unlocked, never in a backup, for one person at a time. Rules are in ClassOffline.swift in Core.
enum SchoolFiles {
    enum Place: String { case copies, outgoing }

    static func folder(_ place: Place) -> URL? {
        guard let base = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else { return nil }
        var url = base.appending(path: "school", directoryHint: .isDirectory).appending(path: place.rawValue, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }

    /// A name of our own making only: letters, digits and dashes, so nothing the server or a file says can point elsewhere.
    private static func safe(_ id: String) -> String? {
        id.range(of: #"^[A-Za-z0-9-]{8,80}$"#, options: .regularExpression) == nil ? nil : id
    }

    static func write(_ data: Data, _ id: String, in place: Place) -> Bool {
        guard let name = safe(id), let url = folder(place)?.appending(path: name) else { return false }
        return (try? data.write(to: url, options: [.atomic, .completeFileProtection])) != nil
    }

    static func read(_ id: String, in place: Place) -> Data? {
        guard let name = safe(id), let url = folder(place)?.appending(path: name) else { return nil }
        return try? Data(contentsOf: url)
    }

    static func has(_ id: String, in place: Place) -> Bool {
        guard let name = safe(id), let url = folder(place)?.appending(path: name) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    static func remove(_ id: String, in place: Place) {
        guard let name = safe(id), let url = folder(place)?.appending(path: name) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    static func names(in place: Place) -> [String] {
        guard let url = folder(place) else { return [] }
        return (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
    }

    static func removeAll(_ place: Place) {
        if let url = folder(place) { try? FileManager.default.removeItem(at: url) }
    }
}

/// What this phone keeps of a student's or a teacher's class work, and what it still has to send.
@MainActor
@Observable
final class SchoolStore {
    static let shared = SchoolStore()

    private(set) var copies: ClassOffline.Copies?
    private(set) var outgoing: ClassOffline.Outgoing?
    /// Whose things these are. Nil until the server, or the kept copy, says who is holding the phone.
    private(set) var person: String?
    private(set) var sending = false
    /// Said once, after work that waited went in.
    var said: String?

    private static let listName = "kept-list"
    /// When what is due was last asked for, so moving between tabs doesn't ask again each time.
    @ObservationIgnored private var askedAt: Date?

    private init() {}

    // MARK: Whose it is

    /// Tells one student's sign-in from another's without writing down who they are.
    static func tag(_ whoami: JSONValue) -> String { WorkOrderPhotos.hex(SHA256.hash(data: Data(ClassOffline.tag(whoami: whoami).utf8))) }

    private func load<T: Decodable>(_ type: T.Type, _ place: SchoolFiles.Place) -> (value: T?, locked: Bool) {
        guard SchoolFiles.has(Self.listName, in: place) else { return (nil, false) }
        // There, but not to be read: the phone is locked. It must not be taken for empty and written over.
        guard let data = SchoolFiles.read(Self.listName, in: place) else { return (nil, true) }
        return (ClassOffline.decoded(type, data), false)
    }

    /// This person holds the phone now. Anything kept for somebody else goes.
    func begin(_ who: String) {
        guard person != who else { return }
        let c = load(ClassOffline.Copies.self, .copies)
        let o = load(ClassOffline.Outgoing.self, .outgoing)
        guard !c.locked, !o.locked else { return }
        if c.value?.person != who { SchoolFiles.removeAll(.copies) }
        if o.value?.person != who { SchoolFiles.removeAll(.outgoing) }
        copies = c.value?.person == who ? c.value : ClassOffline.Copies(person: who)
        outgoing = o.value?.person == who ? o.value : ClassOffline.Outgoing(person: who)
        person = who
    }

    /// A student opened the app with no signal: the copy says whose it is. Nil when there is none.
    func openKept() -> ClassOffline.School? {
        if let person, let school = copies?.school, copies?.person == person { return school }
        guard let kept = load(ClassOffline.Copies.self, .copies).value, let school = kept.school else { return nil }
        begin(kept.person)
        return school
    }

    /// Nothing of this person's stays in the app's memory. What is on the phone stays until wipe or the next person.
    func close() {
        copies = nil
        outgoing = nil
        person = nil
        said = nil
        askedAt = nil
    }

    /// keepOutgoing: the sign-in ran out by itself. What is not sent yet waits for the same person to sign in again, and goes if somebody else does.
    func wipe(keepOutgoing: Bool = false) {
        close()
        SchoolFiles.removeAll(.copies)
        if !keepOutgoing { SchoolFiles.removeAll(.outgoing) }
    }

    private func saveCopies() {
        guard person != nil, let copies, let data = ClassOffline.encoded(copies) else { return }
        _ = SchoolFiles.write(data, Self.listName, in: .copies)
    }

    /// False when it could not be written, so nobody is told it is kept when it isn't.
    @discardableResult private func saveOutgoing() -> Bool {
        guard person != nil, let outgoing else { return false }
        if outgoing.isEmpty {
            SchoolFiles.remove(Self.listName, in: .outgoing)
            return true
        }
        guard let data = ClassOffline.encoded(outgoing) else { return false }
        return SchoolFiles.write(data, Self.listName, in: .outgoing)
    }

    // MARK: Kept to read

    /// What is due, fresh from the school, with its small files.
    func takeSchool(whoami: JSONValue, home: JSONValue) async {
        if person != nil, let askedAt, Date().timeIntervalSince(askedAt) < 300 { return await sendAll() }
        guard let reply = try? await Backend.shared.call(.my_work_to_take, .object([:])), let who = reply["person"]?.string else { return }
        begin("student:" + who)
        guard person == "student:" + who else { return }
        askedAt = Date()
        guard reply["allowed"]?.bool == true else {
            // The district turned it off: the copies go, and what is not sent yet still goes in.
            SchoolFiles.removeAll(.copies)
            copies = ClassOffline.Copies(person: "student:" + who)
            return
        }
        let school = ClassOffline.School(whoami: whoami, home: home, reply: reply, before: copies?.school)
        copies?.school = school
        saveCopies()
        await fetch(school.files)
        await sendAll()
    }

    /// One assignment's turned-in work, for its teacher. Returns what stopped it, or nil.
    func takeDesk(_ assignment: String) async -> String? {
        guard let owner = person else { return Outbox.notWhileOfflineWords }
        do {
            let reply = try await Backend.shared.call(.grading_to_take, .object(["p_assignment": .string(assignment)]))
            if let refused = LearningScreens.refusal(reply) { return refused }
            guard person == owner, let desk = ClassOffline.Desk(reply: reply) else { return "That could not be kept. Try again." }
            var desks = (copies?.desks ?? []).filter { $0.id != assignment }
            if desks.count >= ClassOffline.Copies.mostDesks {
                return "You are keeping \(ClassOffline.Copies.mostDesks) already. Take one off the phone first."
            }
            desks.append(desk)
            copies?.desks = desks
            saveCopies()
            await fetch(desk.files)
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    func dropDesk(_ assignment: String) {
        copies?.desks.removeAll { $0.id == assignment }
        saveCopies()
        tidyFiles()
    }

    func desk(_ assignment: String) -> ClassOffline.Desk? { copies?.desks.first { $0.id == assignment } }
    var waiting: [ClassOffline.Waiting] { outgoing?.grades ?? [] }

    func keep(screen: JSONValue, for key: String) {
        guard copies?.school != nil, ClassOffline.School.mayKeep(key) else { return }
        copies?.school?.keep(screen: screen, for: key)
        saveCopies()
    }

    func screen(_ key: String) -> (JSONValue, Date)? {
        guard let school = copies?.school, let kept = school.screens[key] else { return nil }
        return (kept, school.screenTimes[key] ?? school.keptAt)
    }

    private func fetch(_ files: [Classroom.ClassFile]) async {
        let owner = person
        for file in files where !SchoolFiles.has(file.id, in: .copies) {
            guard let data = try? await Backend.shared.downloadClassFile(file), data.count <= ClassOffline.mostFileBytes else { continue }
            guard person == owner, owner != nil else { return }     // signed out, or somebody else, while it was on its way
            _ = SchoolFiles.write(data, file.id, in: .copies)
        }
        tidyFiles()
    }

    /// A file nothing here names any more goes.
    private func tidyFiles() {
        guard person != nil, let copies else { return }
        let named = Set((copies.school?.files ?? []).map(\.id) + copies.desks.flatMap(\.files).map(\.id) + [Self.listName])
        for name in SchoolFiles.names(in: .copies) where !named.contains(name) { SchoolFiles.remove(name, in: .copies) }
    }

    // MARK: Waiting to go

    func unsent(_ assignment: String) -> ClassOffline.Unsent? { outgoing?.work.first { $0.assignment == assignment } }

    /// Keeps a student's work. False when the phone could not.
    func put(_ work: ClassOffline.Unsent) -> Bool {
        guard person != nil else { return false }
        outgoing?.put(work)
        return saveOutgoing()
    }

    /// Keeps a photo or a file on the phone until it can go.
    func keepFile(_ picked: PickedDocument) -> ClassOffline.LocalFile? {
        guard person != nil else { return nil }
        let plain = (picked.name as NSString).deletingPathExtension
        let file = ClassOffline.LocalFile(name: "\(plain.isEmpty ? "File" : plain).\(picked.ext)", ext: picked.ext, bytes: picked.data.count)
        return SchoolFiles.write(picked.data, file.id, in: .outgoing) ? file : nil
    }

    func drop(_ assignment: String) {
        for file in unsent(assignment)?.localFiles ?? [] { SchoolFiles.remove(file.id, in: .outgoing) }
        outgoing?.work.removeAll { $0.assignment == assignment }
        saveOutgoing()
    }

    func dropFile(_ id: String) { SchoolFiles.remove(id, in: .outgoing) }

    func dropWaiting(_ id: String) {
        outgoing?.grades.removeAll { $0.id == id }
        saveOutgoing()
    }

    /// Asks the server, and when there is no signal keeps a teacher's grade or comment on work this phone has. The answer then says it was kept.
    func callOrKeep(_ call: ServerCall, _ args: JSONValue) async throws -> JSONValue {
        do {
            return try await Backend.shared.call(call, args)
        } catch where Outbox.isOffline(error) {
            guard person != nil, var out = outgoing, out.keep(call, args, desks: copies?.desks ?? []) else { throw error }
            let before = outgoing
            outgoing = out
            guard saveOutgoing() else {
                outgoing = before
                throw error
            }
            return .object(["allowed": .bool(true), "kept": .bool(true)])
        }
    }

    /// Sends everything that is ready, in the order it was made. Stops at the first that still finds no signal.
    func sendAll() async {
        // A locked phone can't read what is kept, and it would look lost
        guard !sending, person != nil, UIApplication.shared.isProtectedDataAvailable else { return }
        sending = true
        defer { sending = false }
        var went: [String] = []
        for work in outgoing?.work ?? [] where work.isGoing {
            guard let words = await send(work) else { return finish(went) }
            if !words.isEmpty { went.append(words) }
        }
        for one in outgoing?.grades ?? [] where one.refused == nil {
            guard await send(one) else { return finish(went) }
        }
        finish(went)
    }

    private func finish(_ went: [String]) {
        if !went.isEmpty { said = went.joined(separator: "\n") }
    }

    /// Sends one piece of a student's work, its photos first. Nil when there is no signal; otherwise what to say, or "".
    func send(_ start: ClassOffline.Unsent, anyway: Bool = false) async -> String? {
        let owner = person
        var work = start
        work.refused = nil
        work.why = nil
        for file in start.localFiles {
            guard let data = SchoolFiles.read(file.id, in: .outgoing) else {
                turnedAway(work, "\(file.name) could not be read from this phone. Add it again.", "file")
                return ""
            }
            do {
                let kept = try await clStore(PickedDocument(data: data, ext: file.ext, name: file.name, text: "", pages: 0), classID: "", assignment: work.assignment)
                guard person == owner else { return nil }
                // The school has this photo now, though the work is not turned in yet
                work.add(sent: kept, for: file)
                if put(work) { SchoolFiles.remove(file.id, in: .outgoing) }
            } catch where Outbox.isOffline(error) {
                return nil
            } catch {
                guard person == owner else { return nil }
                turnedAway(work, "\(file.name): \(Assistant.message(error))", "file")
                return ""
            }
        }
        do {
            let reply = try await Backend.shared.call(.submit_work_later, work.args(anyway: anyway))
            guard person == owner else { return nil }
            switch ClassOffline.sent(reply) {
            case .done:
                drop(start.assignment)
                askedAt = nil
                return "\(work.title): \(FamilyApp.turnedInWords(reply))"
            case let .no(reason, why):
                work.theirs = reply["theirs"]?.string
                turnedAway(work, reason, why)
                return ""
            }
        } catch where Outbox.isOffline(error) {
            return nil
        } catch {
            guard person == owner else { return nil }
            turnedAway(work, Assistant.message(error), nil)
            return ""
        }
    }

    private func turnedAway(_ start: ClassOffline.Unsent, _ reason: String, _ why: String?) {
        var work = start
        work.refused = reason
        work.why = why
        _ = put(work)
    }

    /// Sends one grade or comment. False when there is no signal.
    @discardableResult func send(_ one: ClassOffline.Waiting, anyway: Bool = false) async -> Bool {
        let owner = person
        do {
            let reply = try await Backend.shared.call(one.call, one.sendArgs(anyway: anyway))
            guard person == owner else { return false }
            switch ClassOffline.sent(reply) {
            case .done:
                dropWaiting(one.id)
            case let .no(reason, why):
                mark(one.id, reason, why, reply["now"])
            }
            return true
        } catch where Outbox.isOffline(error) {
            return false
        } catch {
            if person == owner { mark(one.id, Assistant.message(error), nil, nil) }
            return true
        }
    }

    private func mark(_ id: String, _ reason: String, _ why: String?, _ theirs: JSONValue?) {
        guard let i = outgoing?.grades.firstIndex(where: { $0.id == id }) else { return }
        outgoing?.grades[i].refused = reason
        outgoing?.grades[i].why = why
        outgoing?.grades[i].theirs = theirs
        saveOutgoing()
    }

    /// One file of a class: from the school, or the copy on this phone when there is no signal.
    static func file(_ file: Classroom.ClassFile) async throws -> Data {
        do {
            return try await Backend.shared.downloadClassFile(file)
        } catch where Outbox.isOffline(error) {
            guard let kept = SchoolFiles.read(file.id, in: .copies) ?? SchoolFiles.read(file.id, in: .outgoing) else { throw error }
            return kept
        }
    }
}
