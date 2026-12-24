import K12StackCore
import SafariServices
import SwiftUI

// What opens outside K12 Stack (0694, 0695), for a student and for a teacher: an outside learning tool, a video, or a live
// class. The server decides again at each press whether this person may, and only its answer holds an address.
//
// A tool opens in Safari's own window over the app (SFSafariViewController): the tool sets a cookie on the first page and
// looks for it on the last, so the whole launch has to stay in one browser. That window keeps its cookies away from Safari
// and from every other app, and K12 Stack can't read what is in it. When it closes, everything it kept is deleted, so the
// next student on the same phone or iPad never finds the last one signed in. A live class opens in the service's own app
// when the phone has it, and otherwise in the browser.

/// Safari's window on one address.
private struct OutsideWindow: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let window = SFSafariViewController(url: url)
        window.dismissButtonStyle = .close
        return window
    }

    func updateUIViewController(_ window: SFSafariViewController, context: Context) {}
}

/// Opens the place an answer named, and forgets what the window kept when it closes.
struct OutsideOpening: ViewModifier {
    @Binding var place: Outside.Place?
    var closed: () -> Void = {}
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content
            .onChange(of: place) { _, now in
                guard let now, now.away else { return }
                openURL(now.url)
                place = nil
            }
            .fullScreenCover(item: window, onDismiss: {
                SFSafariViewController.DataStore.default.clearWebsiteData(completionHandler: nil)
                closed()
            }) { here in
                OutsideWindow(url: here.url).ignoresSafeArea()
            }
    }

    private var window: Binding<Outside.Place?> {
        Binding(get: { place?.away == false ? place : nil }, set: { place = $0 })
    }
}

/// The doors on a class page, a piece of work or a quiz: one row of a list, with why a shut one is shut.
struct OutsideDoors: View {
    let doors: [Outside.Door]
    @State private var opening: String?
    @State private var place: Outside.Place?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(doors) { door in
                VStack(alignment: .leading, spacing: 6) {
                    LERow(title: door.title, detail: schoolWords(door.line), more: door.why.map { schoolWords($0) } ?? "")
                    if door.isOpen {
                        Button { Task { await open(door) } } label: {
                            if opening == door.id {
                                ProgressView()
                            } else {
                                Label(schoolWords(door.label), systemImage: door.isMeeting ? "video" : "arrow.up.forward.app").fontWeight(.semibold)
                            }
                        }
                        .disabled(opening != nil)
                        .accessibilityLabel("\(schoolWords(door.label)): \(door.title)")
                    }
                }
            }
            if let problem {
                Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(Color.orange)
            }
        }
        .buttonStyle(.borderless)
        .modifier(OutsideOpening(place: $place))
    }

    private func open(_ door: Outside.Door) async {
        guard let call = door.call else { return }
        opening = door.id
        defer { opening = nil }
        do {
            let reply = try await leCall(call, door.args)
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
            } else if let there = Outside.place(reply) {
                problem = nil
                place = there
            } else {
                problem = Outside.unsafeWords
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One press that opens a tool as its teacher, from Class tools: the tool itself, or its page for picking an item.
struct OutsideButton: View {
    let label: String
    let call: ServerCall
    let args: JSONValue
    /// Runs when the tool's window closes, such as reading what was picked in it.
    var closed: () -> Void = {}
    @State private var working = false
    @State private var place: Outside.Place?
    @State private var problem: String?

    var body: some View {
        Button { Task { await open() } } label: {
            if working { ProgressView() } else { Text(staffWords(label)) }
        }
        .disabled(working)
        .modifier(OutsideOpening(place: $place, closed: closed))
        .alert("The tool didn't open", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func open() async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(call, args)
            if let refused = LearningScreens.refusal(reply) {
                problem = staffWords(refused)
            } else if let there = Outside.place(reply) {
                place = there
            } else {
                problem = "The tool's address isn't a secure web address, so the phone won't open it. Ask the System Architect to check the tool."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// What a locked-down test or a check for copying does for one piece of work, and whether the district has connected one. The
/// server describes it (learning/Outside tools, 0695).
struct OutsideCheckView: View {
    let assignment: String

    var body: some View {
        GovernanceScreenView(stack: "learning", screen: "Outside tools", title: staffWords("Outside tools"), ref: "work/\(assignment)")
    }
}
