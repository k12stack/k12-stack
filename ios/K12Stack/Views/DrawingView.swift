import K12StackCore
import PDFKit
import SwiftUI

// A drawing sheet on the phone (0461): the page, with every mark in a layer of its own over it. Pinch or use the buttons to
// look closer. Pin a place or draw a shape, then say what it is; a pin can open a question or a punch item. The file itself
// never changes, and a mark's place is a share of the page, so the website shows it in the same spot.

struct DrawingView: View {
    let drawing: GovernanceScreens.Drawing
    let changed: (String) -> Void

    private enum Tool { case look, pin, draw }

    @Environment(\.dismiss) private var dismiss
    @State private var document: PDFDocument?
    @State private var picture: UIImage?
    @State private var page = 1
    @State private var problem: String?
    @State private var tool = Tool.look
    @State private var zoom: CGFloat = 1
    @State private var pinching: CGFloat = 1
    @State private var line: [CGPoint] = []
    @State private var acting: GovernanceScreens.Action?
    @State private var said: String?

    var body: some View {
        VStack(spacing: 0) {
            if let picture {
                sheet(picture)
            } else if let problem {
                ContentUnavailableView("The drawing could not be opened", systemImage: "exclamationmark.triangle", description: Text(problem))
            } else {
                ProgressView("Opening the drawing").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let words = hint {
                Text(words).font(.footnote).foregroundStyle(.secondary).padding(8).frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(drawing.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                if let count = document?.pageCount, count > 1 {
                    Button("Page before", systemImage: "chevron.left") { turn(-1) }.disabled(page <= 1)
                    Button("Next page", systemImage: "chevron.right") { turn(1) }.disabled(page >= count)
                }
                Button("Smaller", systemImage: "minus.magnifyingglass") { zoom = max(1, zoom - 1) }.disabled(zoom <= 1)
                Button("Larger", systemImage: "plus.magnifyingglass") { zoom = min(6, zoom + 1) }.disabled(zoom >= 6)
                Spacer()
                if drawing.pin != nil {
                    Button("Pin a place", systemImage: tool == .pin ? "mappin.circle.fill" : "mappin.circle") { choose(.pin) }
                }
                if drawing.draw != nil {
                    Button("Draw a shape", systemImage: tool == .draw ? "pencil.circle.fill" : "pencil.circle") { choose(.draw) }
                }
            }
        }
        .task { await load() }
        .sheet(item: $acting) { picked in
            NavigationStack {
                GovernanceActionForm(action: picked) { words in
                    acting = nil
                    changed(words)
                    dismiss()
                }
            }
        }
    }

    private var hint: String? {
        switch tool {
        case .pin: return "Press the place on the sheet."
        case .draw: return "Draw around it with your finger."
        case .look: return said
        }
    }

    private func choose(_ next: Tool) {
        tool = tool == next ? .look : next
        line = []
    }

    private func turn(_ by: Int) {
        page += by
        paint()
    }

    private func sheet(_ picture: UIImage) -> some View {
        GeometryReader { room in
            let wide = room.size.width * zoom * pinching
            let tall = wide * picture.size.height / max(1, picture.size.width)
            ScrollView([.horizontal, .vertical]) {
                Image(uiImage: picture)
                    .resizable()
                    .frame(width: wide, height: tall)
                    .overlay(alignment: .topLeading) { marks(wide, tall) }
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { spot in
                        guard tool == .pin, let pin = drawing.pin else { return }
                        place(pin, kind: "pin", [spot], wide, tall)
                    }
                    .gesture(sketch(wide, tall), including: tool == .draw ? .all : .subviews)
            }
            .scrollDisabled(tool == .draw)
            .simultaneousGesture(MagnifyGesture()
                .onChanged { pinching = min(6 / zoom, max(1 / zoom, $0.magnification)) }
                .onEnded { _ in
                    zoom = min(6, max(1, zoom * pinching))
                    pinching = 1
                })
        }
        .accessibilityLabel("\(drawing.title), with \(drawing.marks.count) marks")
    }

    private func sketch(_ wide: CGFloat, _ tall: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .local)
            .onChanged { line.append($0.location) }
            .onEnded { _ in
                let made = line
                line = []
                guard made.count > 2, let draw = drawing.draw else { return }
                place(draw, kind: "cloud", made, wide, tall)
            }
    }

    private func place(_ action: GovernanceScreens.Action, kind: String, _ spots: [CGPoint], _ wide: CGFloat, _ tall: CGFloat) {
        tool = .look
        let points = spots.map { GovernanceScreens.Drawing.Place(x: Double($0.x / wide), y: Double($0.y / tall)) }
        acting = GovernanceScreens.Drawing.placed(action, kind: kind, points: points, page: page)
    }

    @ViewBuilder private func marks(_ wide: CGFloat, _ tall: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(drawing.marks.filter { $0.page == page }) { mark in
                if mark.isPin, let spot = mark.points.first {
                    Button {
                        said = mark.words
                    } label: {
                        Image(systemName: "mappin.circle.fill")
                            .font(.title2)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(Color.white, color(mark.tone))
                    }
                    .buttonStyle(.plain)
                    .position(x: spot.x * wide, y: spot.y * tall)
                    .accessibilityLabel(mark.words)
                } else {
                    trace(mark.points.map { CGPoint(x: $0.x * wide, y: $0.y * tall) })
                        .stroke(Color.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        .accessibilityLabel(mark.words)
                }
            }
            if line.count > 1 {
                trace(line).stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: wide, height: tall, alignment: .topLeading)
    }

    private func trace(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        return path
    }

    private func color(_ tone: GovernanceScreens.Tone) -> Color {
        switch tone {
        case .ok: return .green
        case .warn: return .orange
        case .bad: return .red
        case .none: return .gray
        }
    }

    private func load() async {
        guard document == nil else { return }
        do {
            let bytes = try await Backend.shared.downloadDocument(path: drawing.path)
            guard let read = PDFDocument(data: bytes), read.pageCount > 0 else {
                problem = "The file isn't a PDF this phone can read."
                return
            }
            document = read
            problem = nil
            paint()
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// The page as a picture, large enough to look closely at a sheet.
    private func paint() {
        guard let shown = document?.page(at: page - 1) else { return }
        let size = shown.bounds(for: .cropBox).size
        let scale = 3000 / max(size.width, size.height, 1)
        picture = shown.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .cropBox)
    }
}
