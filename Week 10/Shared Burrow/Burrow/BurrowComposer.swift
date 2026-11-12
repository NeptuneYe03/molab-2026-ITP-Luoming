import Foundation
import PhotosUI
import SwiftUI
import UIKit

struct BurrowComposer: View {
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var link = ""
    @State private var pickedItem: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var loadedItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var errorMessage: String?
    @State private var draftID = UUID().uuidString
    @State private var createdAt = Date()
    @State private var saving = false
    var allowsPhotos = true
    let onSave: (BurrowNote, Data?) async throws -> Void

    private var loadingPhoto: Bool { pickedItem != loadedItem }

    var body: some View {
        NavigationStack {
            Form {
                if allowsPhotos {
                    Section("Photo") {
                        PhotosPicker(selection: $pickedItem, matching: .images) {
                            Label("Choose photo", systemImage: "photo")
                        }

                        Button("Take photo", systemImage: "camera") {
                            if UIImagePickerController.isSourceTypeAvailable(.camera),
                               Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") is String {
                                showingCamera = true
                            } else {
                                errorMessage = "Use an iPhone with camera access configured, or choose a photo from the library."
                            }
                        }
                        .disabled(loadingPhoto)

                        if loadingPhoto {
                            ProgressView("Loading photo…")
                        } else if let photo {
                            Image(uiImage: photo)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 200)
                                .accessibilityLabel("Selected photo")
                            Button("Remove photo", role: .destructive) {
                                pickedItem = nil
                                loadedItem = nil
                                self.photo = nil
                            }
                        }
                    }
                }
                Section("Note") {
                    TextField("What do you want to remember?", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section("Bookmark") {
                    TextField("https://example.com", text: $link)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .disabled(saving)
            .navigationTitle(allowsPhotos ? "New note" : "New shared note")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                        .disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "Saving…" : "Save") { Task { await save() } }
                        .disabled(saving || loadingPhoto || (photo == nil && cleaned(note).isEmpty && cleaned(link).isEmpty))
                }
            }
            .interactiveDismissDisabled(saving)
            .task(id: pickedItem) {
                guard let item = pickedItem else { return }
                do {
                    guard let data = try await item.loadTransferable(type: Data.self),
                          let image = UIImage(data: data) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    guard !Task.isCancelled, item == pickedItem else { return }
                    photo = image
                    loadedItem = item
                } catch {
                    guard !Task.isCancelled, item == pickedItem else { return }
                    pickedItem = loadedItem
                    errorMessage = "That photo couldn’t be loaded. Try another one."
                }
            }
            .fullScreenCover(isPresented: $showingCamera) {
                BurrowCamera { image in
                    if let image {
                        pickedItem = nil
                        loadedItem = nil
                        photo = image
                    }
                    showingCamera = false
                }
                .ignoresSafeArea()
            }
            .alert("Burrow", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func cleaned(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() async {
        guard !saving else { return }
        let linkText = cleaned(link)
        var url: URL?
        if !linkText.isEmpty {
            let candidate = linkText.contains("://") ? linkText : "https://" + linkText
            guard let parsed = URL(string: candidate),
                  let scheme = parsed.scheme?.lowercased(),
                  ["http", "https"].contains(scheme),
                  let host = parsed.host, !host.isEmpty else {
                errorMessage = "Enter a valid web link."
                return
            }
            url = parsed
        }

        let photoData = photo.flatMap { BurrowNotebook.jpeg(from: $0) }
        if photo != nil && photoData == nil {
            errorMessage = "That photo couldn’t be saved."
            return
        }
        let entry = BurrowNote(
            id: draftID, text: cleaned(note), link: url?.absoluteString,
            hasPhoto: photoData != nil, createdAt: createdAt
        )
        saving = true
        defer { saving = false }
        do {
            try await onSave(entry, photoData)
            dismiss()
        } catch {
            errorMessage = "Couldn’t save the note. You can retry with the same draft.\n\n\(error.localizedDescription)"
        }
    }
}

private struct BurrowCamera: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void

        init(onFinish: @escaping (UIImage?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
