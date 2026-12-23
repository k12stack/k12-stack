import K12StackCore
import PhotosUI
import SwiftUI

/// Photos kept on a work order (Facilities 0235): a row of thumbnails, and Add photo for whoever opened the work
/// order, its technician or a Facilities manager. The server decides who may add; the phone only shows it.
struct WorkOrderPhotosSection: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var photos: WorkOrderPhotos?
    @State private var picked: PhotosPickerItem?
    @State private var camera = false
    @State private var adding = false
    @State private var problem: String?
    @State private var showing: WorkOrderPhotos.Photo?

    var body: some View {
        if let photos {
            if photos.allowed, !photos.photos.isEmpty || photos.mayAdd { section(photos) }
        } else {
            Color.clear.frame(height: 0)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .task(id: id) { self.photos = await model.workOrderPhotos(id) }
        }
    }

    @ViewBuilder private func section(_ photos: WorkOrderPhotos) -> some View {
            Section {
                if !photos.photos.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(photos.photos) { photo in
                                Button { showing = photo } label: {
                                    StoredPhoto(path: photo.path)
                                        .frame(width: 92, height: 92)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("Photo \(photo.at)"))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                if photos.mayAdd, !photos.isFull, model.me?.visitor == true {
                    NoFilesOfYourOwn()
                } else if photos.mayAdd, !photos.isFull {
                    HStack {
                        PhotosPicker(selection: $picked, matching: .images) {
                            Label("Add a photo", systemImage: "photo.badge.plus")
                        }
                        Spacer()
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { camera = true } label: {
                                Label("Take a photo", systemImage: "camera")
                                    .labelStyle(.iconOnly)
                            }
                            .accessibilityLabel(Text("Take a photo"))
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(adding)
                }
                if adding {
                    Label("Saving the photo", systemImage: "arrow.up.circle")
                        .foregroundStyle(.secondary)
                }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("Photos")
            } footer: {
                if photos.mayAdd {
                    Text("Anyone in the district who can open this work order can see its photos. A photo can't be taken off once it is added.")
                }
            }
            .onChange(of: picked) { _, item in
                guard let item else { return }
                Task {
                    picked = nil
                    guard let data = try? await item.loadTransferable(type: Data.self), let jpeg = PhotoPrep.jpeg(from: data) else {
                        problem = String(localized: "That photo could not be opened.")
                        return
                    }
                    await add(jpeg)
                }
            }
            .fullScreenCover(isPresented: $camera) {
                CameraPicker { image in
                    if let jpeg = PhotoPrep.jpeg(from: image) { Task { await add(jpeg) } }
                }
                .ignoresSafeArea()
            }
            .sheet(item: $showing) { photo in
                NavigationStack {
                    StoredPhoto(path: photo.path, fit: true)
                        .padding()
                        .navigationTitle(id)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) { Button("Done") { showing = nil } }
                        }
                }
            }
    }

    private func add(_ jpeg: Data) async {
        adding = true
        problem = nil
        defer { adding = false }
        if let stopped = await model.addPhoto(jpeg, to: id) {
            problem = stopped
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        photos = await model.workOrderPhotos(id)
    }
}

/// One stored photo, read as the signed-in person.
struct StoredPhoto: View {
    @Environment(AppModel.self) private var model
    let path: String
    var fit = false
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: fit ? .fit : .fill)
                    .accessibilityLabel("Photo")
            } else {
                Rectangle().fill(.quaternary)
                    .overlay { ProgressView() }
            }
        }
        .task(id: path) {
            if let data = await model.photo(path) { image = UIImage(data: data) }
        }
    }
}
