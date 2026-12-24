import CryptoKit
import Foundation
import K12StackCore
import Security

/// The app's only door to the network. Every call goes to the district's own K12 Stack server, as the signed-in
/// person, through the server functions listed in ServerCall. Nothing is sent anywhere else.
actor Backend: ServerTransport {
    static let shared = Backend()

    private let keychain = KeychainStore()
    private let network: URLSession
    /// For the district's own services (EdgeFunction), which may wait on a model for up to a minute.
    private let slowNetwork: URLSession
    private var loaded = false
    private var tokens: SessionTokens?
    private var refreshing: Task<SessionTokens, Error>?

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.timeoutIntervalForRequest = 20
        configuration.waitsForConnectivity = false
        network = URLSession(configuration: configuration)
        let slow = URLSessionConfiguration.ephemeral
        slow.requestCachePolicy = .reloadIgnoringLocalCacheData
        slow.urlCache = nil
        slow.httpCookieStorage = nil
        slow.timeoutIntervalForRequest = ServerRequests.functionTimeout
        slow.waitsForConnectivity = false
        slowNetwork = URLSession(configuration: slow)
    }

    // MARK: Session

    private func endpoints() throws -> ServerRequests {
        guard let address = LocalSettings.serverAddress else { throw ServerError.notSetUp }
        return ServerRequests(address: address)
    }

    func session() -> SessionTokens? {
        if !loaded {
            loaded = true
            if let data = keychain.read(KeychainStore.sessionAccount) {
                tokens = try? JSONDecoder().decode(SessionTokens.self, from: data)
            }
        }
        return tokens
    }

    private func keep(_ new: SessionTokens?) {
        loaded = true
        tokens = new
        if let new, let data = try? JSONEncoder().encode(new) {
            keychain.save(data, account: KeychainStore.sessionAccount)
        } else {
            keychain.delete(KeychainStore.sessionAccount)
        }
    }

    /// A token that is good for the next call, trading the refresh token for a new one when it is about to run out.
    private func accessToken(forceRefresh: Bool = false) async throws -> String {
        guard let current = session() else { throw ServerError.signedOut }
        if !forceRefresh, !current.needsRefresh() { return current.accessToken }
        if let refreshing { return try await refreshing.value.accessToken }
        let request = try endpoints().refresh(refreshToken: current.refreshToken)
        let network = network
        let task = Task<SessionTokens, Error> {
            let data = try await Self.send(request, on: network)
            guard var fresh = SessionTokens(tokenReply: try JSONValue.parse(data)) else { throw ServerError.unreadable }
            if fresh.email == nil { fresh.email = current.email }
            fresh.forPublicPages = current.forPublicPages
            return fresh
        }
        refreshing = task
        defer { refreshing = nil }
        do {
            let fresh = try await task.value
            keep(fresh)
            return fresh.accessToken
        } catch let error as ServerError {
            // The server no longer accepts this session. A network failure keeps it for the next try.
            if case let .rejected(status, _, _) = error, (400..<500).contains(status), status != 429 {
                keep(nil)
                throw ServerError.signedOut
            }
            throw error
        }
    }

    // MARK: Server functions

    func call(_ function: ServerCall, _ args: JSONValue) async throws -> JSONValue {
        let requests = try endpoints()
        let token = try await accessToken()
        do {
            return try JSONValue.parse(try await Self.send(requests.rpc(function, args: args, accessToken: token), on: network))
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            return try JSONValue.parse(try await Self.send(requests.rpc(function, args: args, accessToken: fresh), on: network))
        }
    }

    /// A server function that can take longer than most: starting a practice district, or loading a whole sheet.
    func callPatiently(_ function: ServerCall, _ args: JSONValue) async throws -> JSONValue {
        let token = try await accessToken()
        return try JSONValue.parse(try await Self.send(try endpoints().rpc(function, args: args, accessToken: token), on: slowNetwork))
    }

    /// One of the district's own services (EdgeFunction), as the signed-in person. Like a server function, it goes
    /// only to the district's own server; the service decides what, if anything, goes further.
    func call(_ function: EdgeFunction, _ body: JSONValue) async throws -> JSONValue {
        let requests = try endpoints()
        let token = try await accessToken()
        do {
            return try JSONValue.parse(try await Self.send(requests.function(function, body: body, accessToken: token), on: slowNetwork))
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            return try JSONValue.parse(try await Self.send(requests.function(function, body: body, accessToken: fresh), on: slowNetwork))
        }
    }

    /// One route of a district service that has several (district-backup's `?do=request`), as the signed-in person.
    func call(_ function: EdgeFunction, route: String, _ body: JSONValue) async throws -> JSONValue {
        let requests = try endpoints()
        let token = try await accessToken()
        do {
            return try JSONValue.parse(try await Self.send(requests.function(function, route: route, body: body, accessToken: token), on: slowNetwork))
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            return try JSONValue.parse(try await Self.send(requests.function(function, route: route, body: body, accessToken: fresh), on: slowNetwork))
        }
    }

    // MARK: A second sign-in step (Core 0288), through the sign-in service's own MFA API

    /// The person's authenticator apps, as the sign-in service lists them.
    func mfaFactors() async throws -> [MFAFactor] {
        MFAFactor.list(fromUser: try JSONValue.parse(try await asPerson { requests, token in requests.authUser(accessToken: token) }))
    }

    /// Starts adding an authenticator app: the link and secret for the person's app. Its set-up finishes with a code.
    func mfaEnroll(name: String) async throws -> MFAEnrollment {
        let reply = try JSONValue.parse(try await asPerson { requests, token in requests.mfaEnroll(name: name, accessToken: token) })
        guard let made = MFAEnrollment(json: reply) else { throw ServerError.unreadable }
        return made
    }

    /// A challenge for one app, to be answered with its code. Returns the challenge id.
    func mfaChallenge(factor: String) async throws -> String {
        let reply = try JSONValue.parse(try await asPerson { requests, token in requests.mfaChallenge(factor: factor, accessToken: token) })
        guard let id = reply["id"]?.string, SignInSecurity.isFactorID(id) else { throw ServerError.unreadable }
        return id
    }

    /// Answers a challenge with the code. The sign-in service answers with a new session, which is kept exactly as a
    /// sign-in's is: in the Keychain, in place of the old one.
    func mfaVerify(factor: String, challenge: String, code: String) async throws {
        let current = session()
        let data = try await asPerson { requests, token in
            requests.mfaVerify(factor: factor, challenge: challenge, code: code, accessToken: token)
        }
        guard var fresh = SessionTokens(tokenReply: try JSONValue.parse(data)) else { throw ServerError.unreadable }
        if fresh.email == nil { fresh.email = current?.email }
        keep(fresh)
    }

    /// Removes one of the person's apps.
    func mfaUnenroll(factor: String) async throws {
        _ = try await asPerson { requests, token in requests.mfaUnenroll(factor: factor, accessToken: token) }
    }

    /// One request to the sign-in service as the signed-in person, once more with a fresh token if it was turned away.
    private func asPerson(slow: Bool = false, _ make: (ServerRequests, String) -> URLRequest?) async throws -> Data {
        let requests = try endpoints()
        let network = slow ? slowNetwork : self.network
        let token = try await accessToken()
        guard let made = make(requests, token) else { throw ServerError.unreadable }
        do {
            return try await Self.send(made, on: network)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = make(requests, fresh) else { throw ServerError.unreadable }
            return try await Self.send(again, on: network)
        }
    }

    // MARK: Made-up files (0548)

    private var papers: [MadeUpFile]?

    /// Our made-up papers, which a visitor to the demo uses in place of their own.
    func madeUpFiles() async -> [MadeUpFile] {
        if let papers { return papers }
        guard let reply = try? await call(.made_up_papers, .object([:])) else { return [] }
        let found = MadeUpFile.list(reply)
        if !found.isEmpty { papers = found }
        return found
    }

    /// A paper of ours, from the website.
    func madeUpFile(_ paper: MadeUpFile) async throws -> Data { try await readStored(paper.stored) }

    /// Whether a file is a visitor's paper of ours, which counts as stored and is never sent. A visitor's own file stops
    /// here, before any of it leaves the phone. False for a district, whose files go to its own private store.
    private func isMadeUp(_ data: Data) async throws -> Bool {
        guard session()?.isAnonymous == true else { return false }
        let sha = WorkOrderPhotos.hex(SHA256.hash(data: data))
        guard await madeUpFiles().contains(where: { $0.sha256 == sha }) else {
            throw ServerError.rejected(status: 403, code: "P0001",
                                       message: String(localized: "The demo takes our made-up files only, so nobody's real records end up here. Your file stayed on your phone."))
        }
        return true
    }

    /// For a visitor, the paper of ours a stored place names. Nil otherwise.
    private func madeUp(at path: String) async throws -> Data? {
        guard session()?.isAnonymous == true, let sha = MadeUpFile.fingerprint(in: path),
              let paper = await madeUpFiles().first(where: { $0.sha256 == sha }) else { return nil }
        return try await madeUpFile(paper)
    }

    /// Store one photo in the district's private work order bucket (Facilities 0235), as the signed-in person.
    func uploadPhoto(_ data: Data, path: String) async throws {
        if try await isMadeUp(data) { return }
        let requests = try endpoints()
        let token = try await accessToken()
        guard let made = requests.uploadPhoto(data, path: path, accessToken: token) else { throw ServerError.unreadable }
        do {
            _ = try await Self.send(made, on: slowNetwork)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.uploadPhoto(data, path: path, accessToken: fresh) else { throw ServerError.unreadable }
            _ = try await Self.send(again, on: slowNetwork)
        }
    }

    /// Store one document (a pay application, an invoice or a quote) in the district's private document bucket
    /// (Core 0125), as the signed-in person.
    func uploadDocument(_ data: Data, path: String) async throws {
        if try await isMadeUp(data) { return }
        let requests = try endpoints()
        let token = try await accessToken()
        guard let made = requests.uploadDocument(data, path: path, accessToken: token) else { throw ServerError.unreadable }
        do {
            _ = try await Self.send(made, on: slowNetwork)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.uploadDocument(data, path: path, accessToken: fresh) else { throw ServerError.unreadable }
            _ = try await Self.send(again, on: slowNetwork)
        }
    }

    /// Read one stored work order photo, as the signed-in person.
    func downloadPhoto(path: String) async throws -> Data {
        if let paper = try await madeUp(at: path) { return paper }
        let requests = try endpoints()
        let token = try await accessToken()
        guard let made = requests.downloadPhoto(path: path, accessToken: token) else { throw ServerError.unreadable }
        do {
            return try await Self.send(made, on: network)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.downloadPhoto(path: path, accessToken: fresh) else { throw ServerError.unreadable }
            return try await Self.send(again, on: network)
        }
    }

    /// Read one stored document (federal documentation, a pay application), as the signed-in person. The bucket's own
    /// rule keeps it inside the person's district.
    func downloadDocument(path: String) async throws -> Data {
        // A file of a class, named by a described screen (0553), is in the class files' own bucket.
        if let kept = ServerRequests.classFilePath(path) {
            return try await downloadClassFile(Classroom.ClassFile(id: path, name: "File", ext: "", path: kept))
        }
        if let paper = try await madeUp(at: path) { return paper }
        if let sample = ServerRequests.sampleURL(path) { return try await Self.send(URLRequest(url: sample), on: network) }
        let requests = try endpoints()
        let token = try await accessToken()
        guard let made = requests.downloadDocument(path: path, accessToken: token) else { throw ServerError.unreadable }
        do {
            return try await Self.send(made, on: network)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.downloadDocument(path: path, accessToken: fresh) else { throw ServerError.unreadable }
            return try await Self.send(again, on: network)
        }
    }

    /// Store one file of a class (Teaching and Learning 0400) at the place the server named, as the signed-in person.
    /// The same file twice is the same file, so the bucket's "already there" is a yes.
    func uploadClassFile(_ data: Data, path: String) async throws {
        if try await isMadeUp(data) { return }
        let requests = try endpoints()
        let token = try await accessToken()
        guard let made = requests.uploadClassFile(data, path: path, accessToken: token) else { throw ServerError.unreadable }
        do {
            _ = try await Self.send(made, on: slowNetwork)
        } catch let error as ServerError {
            guard case let .rejected(status, _, message) = error else { throw error }
            if status == 409 || message.localizedCaseInsensitiveContains("already exists") || message.localizedCaseInsensitiveContains("duplicate") { return }
            guard status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.uploadClassFile(data, path: path, accessToken: fresh) else { throw ServerError.unreadable }
            _ = try await Self.send(again, on: slowNetwork)
        }
    }

    /// One of a district's public pages: as the person when there is a session, and with no sign-in when there is none.
    func publicPage(_ function: ServerCall, _ args: JSONValue) async throws -> JSONValue {
        if session() != nil { return try await call(function, args) }
        guard let made = try endpoints().publicRPC(function, args: args) else { throw ServerError.signedOut }
        return try JSONValue.parse(try await Self.send(made, on: network))
    }

    // MARK: A class of young children (0692)

    /// One of the doors of the picture view. Nobody's sign-in goes with it, whoever is signed in on this device: the word of a
    /// badge, a device or a session is in what is sent, and the server decides by that alone.
    func childCall(_ function: ServerCall, _ args: JSONValue) async throws -> JSONValue {
        guard function.isForChildren, let made = try endpoints().publicRPC(function, args: args) else { throw ServerError.signedOut }
        return try JSONValue.parse(try await Self.send(made, on: network))
    }

    /// What a child made, or a picture on their work, through the district's own service, with no sign-in either.
    func childFile(_ function: EdgeFunction, _ body: JSONValue) async throws -> Data {
        guard let made = try endpoints().publicFunction(function, body: body) else { throw ServerError.signedOut }
        return try await Self.send(made, on: slowNetwork)
    }

    /// Whether the one signed in here is a visitor to the demo, with no account of their own.
    func isVisitor() -> Bool { session()?.isAnonymous ?? false }

    /// The word that shows a class's pictures on this device until closing time. It is in the Keychain, so a restart keeps the
    /// class open and an unlocked phone shows nobody's sign-in.
    func classDevice() -> String? {
        keychain.read(KeychainStore.classAccount).flatMap { String(data: $0, encoding: .utf8) }.flatMap { PictureClass.word($0) }
    }

    func keepClassDevice(_ word: String?) {
        if let word { keychain.save(Data(word.utf8), account: KeychainStore.classAccount) } else { keychain.delete(KeychainStore.classAccount) }
    }

    /// Read a stored file (a Board paper, a grievance's paper), as the signed-in person, and check it against its
    /// fingerprint. The demo's own papers come from the website, which serves them to anyone.
    func readStored(_ file: StoredFile) async throws -> Data {
        let data: Data
        if file.sampleName != nil {
            guard let made = try endpoints().sample(file) else { throw ServerError.unreadable }
            data = try await Self.send(made, on: network)
        } else if let paper = try await madeUp(at: file.path) {
            data = paper
        } else {
            data = try await asPerson(slow: true) { requests, token in requests.readStored(file, accessToken: token) }
        }
        guard file.matches(WorkOrderPhotos.hex(SHA256.hash(data: data))) else { throw ServerError.unreadable }
        return data
    }

    /// Store a file where the server said. The same file again is already there, which is no failure.
    func putStored(_ file: StoredFile, data: Data) async throws {
        if try await isMadeUp(data) { return }
        do {
            _ = try await asPerson(slow: true) { requests, token in requests.putStored(file, data: data, accessToken: token) }
        } catch let error as ServerError {
            guard case let .rejected(status, _, message) = error,
                  status == 409 || message.localizedCaseInsensitiveContains("exists") || message.localizedCaseInsensitiveContains("duplicate") else { throw error }
        }
    }

    /// Remove a stored file, and make sure it is gone. False when it is still there, so nobody writes down that it isn't.
    func removeStored(_ file: StoredFile) async throws -> Bool {
        do {
            _ = try await asPerson { requests, token in requests.removeStored(file, accessToken: token) }
        } catch let error as ServerError {
            // Refused, or already gone: the look below tells which.
            guard case .rejected = error else { throw error }
        }
        do {
            _ = try await asPerson(slow: true) { requests, token in requests.readStored(file, accessToken: token) }
            return false
        } catch let error as ServerError {
            // Storage answers 400 or 404 when there is no such file. Anything else proves nothing.
            guard case let .rejected(status, _, _) = error, status == 400 || status == 404 else { throw error }
            return true
        }
    }

    /// Store a record's PDF, or the copy made of it, in the district's private store for records to release (0371).
    /// madeHere: the copy with words blacked out, which a visitor makes of a paper of ours. The demo keeps no copy of it.
    func uploadRelease(_ data: Data, path: String, madeHere: Bool = false) async throws {
        if madeHere, session()?.isAnonymous == true { return }
        if try await isMadeUp(data) { return }
        let requests = try endpoints()
        let token = try await accessToken()
        guard let made = requests.uploadRelease(data, path: path, accessToken: token) else { throw ServerError.unreadable }
        do {
            _ = try await Self.send(made, on: slowNetwork)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error else { throw error }
            // The same bytes are already there under their own fingerprint: that is the same file.
            if status == 409 { return }
            guard status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.uploadRelease(data, path: path, accessToken: fresh) else { throw ServerError.unreadable }
            _ = try await Self.send(again, on: slowNetwork)
        }
    }

    /// Read one file of a class, as the signed-in person. The bucket's own rule checks them again. A made-up file of
    /// the demo district is kept with the district's own website, and holds nothing about anyone.
    func downloadClassFile(_ file: Classroom.ClassFile) async throws -> Data {
        if file.sample != nil {
            guard let url = file.sampleURL(web: LocalSettings.serverAddress?.web) else { throw ServerError.unreadable }
            return try await Self.send(URLRequest(url: url), on: network)
        }
        if let paper = try await madeUp(at: file.path) { return paper }
        let requests = try endpoints()
        let token = try await accessToken()
        guard let made = requests.downloadClassFile(path: file.path, accessToken: token) else { throw ServerError.unreadable }
        do {
            return try await Self.send(made, on: slowNetwork)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.downloadClassFile(path: file.path, accessToken: fresh) else { throw ServerError.unreadable }
            return try await Self.send(again, on: slowNetwork)
        }
    }

    /// One file of a set of records to release, as the signed-in person: the original, or what goes out (0371).
    func downloadReleaseFile(_ file: String, which: String) async throws -> Data {
        let requests = try endpoints()
        let access = try await accessToken()
        guard let made = requests.releaseFile(file, which: which, accessToken: access) else { throw ServerError.unreadable }
        do {
            return try await Self.send(made, on: slowNetwork)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.releaseFile(file, which: which, accessToken: fresh) else { throw ServerError.unreadable }
            return try await Self.send(again, on: slowNetwork)
        }
    }

    /// The document a signer signs, by the signing link's token, as the signed-in person.
    func downloadSignatureFile(token: String) async throws -> Data {
        let requests = try endpoints()
        let access = try await accessToken()
        guard let made = requests.signatureFile(token: token, accessToken: access) else { throw ServerError.unreadable }
        do {
            return try await Self.send(made, on: network)
        } catch let error as ServerError {
            guard case let .rejected(status, _, _) = error, status == 401 else { throw error }
            let fresh = try await accessToken(forceRefresh: true)
            guard let again = requests.signatureFile(token: token, accessToken: fresh) else { throw ServerError.unreadable }
            return try await Self.send(again, on: network)
        }
    }

    /// The demo district's people, once each (demo_people). Empty where the server is a district's own and has no demo.
    func demoPeople() async -> [DemoPerson] {
        guard let reply = try? await call(.demo_people, .object([:])) else { return [] }
        return DemoPerson.list(from: reply)
    }

    /// Deletes this visitor's private copy of the demo district. It can take longer than other calls (0183), so it waits
    /// as long as the server allows it.
    func resetDemoCopy() async throws -> JSONValue {
        let token = try await accessToken()
        return try JSONValue.parse(try await Self.send(try endpoints().rpc(.reset_sandbox, args: .object([:]), accessToken: token),
                                                       on: slowNetwork))
    }

    // MARK: Sign-in

    /// The sign-in providers the district turned on, by the names the sign-in service uses.
    /// Nil when the server could not be reached or did not answer, which is not the same as none turned on.
    func providers() async -> Set<String>? {
        guard let requests = try? endpoints(),
              let data = try? await Self.send(requests.authSettings(), on: network),
              let external = try? JSONValue.parse(data)["external"]?.object
        else { return nil }
        return Set(external.filter { $0.value.bool == true }.keys)
    }

    struct WebSignIn: Sendable {
        let url: URL
        let verifier: String
    }

    func beginWebSignIn(provider: String) throws -> WebSignIn {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { throw ServerError.unreadable }
        let verifier = PKCE.verifier(fromRandomBytes: bytes)
        let challenge = PKCE.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
        return WebSignIn(url: try endpoints().authorizeURL(provider: provider, codeChallenge: challenge), verifier: verifier)
    }

    func finishWebSignIn(callback: URL, verifier: String) async throws {
        let requests = try endpoints()
        let code = try requests.authorizationCode(from: callback)
        let data = try await Self.send(requests.pkceToken(code: code, verifier: verifier), on: network)
        guard let fresh = SessionTokens(tokenReply: try JSONValue.parse(data)) else { throw ServerError.unreadable }
        keep(fresh)
    }

    /// A visitor session for the demo district, as the web App starts one. It is not a staff account.
    func signInAsVisitor() async throws {
        if let current = session(), current.isAnonymous { return }
        let data = try await Self.send(try endpoints().anonymous(), on: network)
        guard let fresh = SessionTokens(tokenReply: try JSONValue.parse(data)) else { throw ServerError.unreadable }
        keep(fresh)
    }

    /// Emails a sign-in code to someone with no staff account (a parent, a trustee), as the district's page does.
    func emailCode(_ email: String) async throws {
        guard let made = try endpoints().emailCode(email) else { throw ServerError.unreadable }
        _ = try await Self.send(made, on: network)
    }

    /// Signs that person in with the code. The session is kept as any other is, and replaces a demo visitor's.
    func checkEmailCode(_ email: String, code: String) async throws {
        guard let made = try endpoints().checkEmailCode(email, code: code) else { throw ServerError.unreadable }
        let data = try await Self.send(made, on: network)
        guard var fresh = SessionTokens(tokenReply: try JSONValue.parse(data)) else { throw ServerError.unreadable }
        if fresh.email == nil { fresh.email = ServerRequests.wholeEmail(email) }
        fresh.forPublicPages = true
        keep(fresh)
    }

    /// Marks this sign-in as a parent's or a student's, so the app never asks it for staff work.
    func keepForPublicPages() {
        guard var current = session() else { return }
        current.forPublicPages = true
        keep(current)
    }

    /// Ends the session on the server where it can, and always removes it from this phone.
    func signOut() async {
        if let current = session(), let requests = try? endpoints() {
            _ = try? await Self.send(requests.signOut(accessToken: current.accessToken), on: network)
        }
        keep(nil)
    }

    /// Forgets the session without a network call, for when the server address changes.
    func forget() {
        keep(nil)
    }

    // MARK: Plumbing

    private static func send(_ request: URLRequest, on network: URLSession) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await network.data(for: request)
        } catch {
            throw ServerError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw ServerError.unreadable }
        guard (200..<300).contains(http.statusCode) else { throw ServerError.from(status: http.statusCode, body: data) }
        return data
    }
}
