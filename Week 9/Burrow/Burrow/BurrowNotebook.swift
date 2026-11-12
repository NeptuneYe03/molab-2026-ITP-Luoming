import FirebaseAuth
import FirebaseFirestore
import Foundation
import UIKit

struct BurrowNote: Codable, Identifiable {
    let id: String
    let text: String
    let link: String?
    let hasPhoto: Bool
    let createdAt: Date

    var bookmarkURL: URL? { link.flatMap { URL(string: $0) } }
}

@MainActor
struct BurrowNotebook {
    static let maxPhotoBytes = 2_000_000

    let uid: String

    static func open() async throws -> BurrowNotebook {
        let auth = Auth.auth()
        if let user = auth.currentUser {
            return BurrowNotebook(uid: user.uid)
        }
        let result = try await auth.signInAnonymously()
        return BurrowNotebook(uid: result.user.uid)
    }

    private var notes: CollectionReference {
        Firestore.firestore().collection("users").document(uid).collection("notes")
    }

    private func photoURL(for note: BurrowNote, createFolder: Bool = false) throws -> URL {
        guard let id = UUID(uuidString: note.id) else {
            throw CocoaError(.fileReadInvalidFileName)
        }

        let fileManager = FileManager.default
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: createFolder
        )
        var photos = appSupport.appendingPathComponent("BurrowLocalPhotos", isDirectory: true)
        let accountFolder = photos.appendingPathComponent(uid, isDirectory: true)
        if createFolder {
            try fileManager.createDirectory(at: accountFolder, withIntermediateDirectories: true)
            var attributes = URLResourceValues()
            attributes.isExcludedFromBackup = true
            try photos.setResourceValues(attributes)
        }
        return accountFolder.appendingPathComponent(id.uuidString + ".jpg")
    }

    func load() async throws -> [BurrowNote] {
        let result = try await notes.order(by: "createdAt", descending: true).getDocuments()
        return try result.documents.map { document in
            let note = try document.data(as: BurrowNote.self)
            guard note.hasPhoto else { return note }

            // Firestore stores the attachment flag, but this installation may
            // not have the attachment itself.
            if let url = try? photoURL(for: note), FileManager.default.fileExists(atPath: url.path) {
                return note
            }
            return BurrowNote(id: note.id, text: note.text, link: note.link,
                              hasPhoto: false, createdAt: note.createdAt)
        }
    }

    func save(_ note: BurrowNote, photo: Data?) async throws {
        if let photo {
            let url = try photoURL(for: note, createFolder: true)
            try photo.write(to: url, options: .atomic)
        }

        // The draft ID stays the same on retry, so a retry overwrites the same
        // local photo and Firestore document instead of creating a second note.
        var fields: [String: Any] = [
            "id": note.id, "text": note.text, "hasPhoto": photo != nil,
            "createdAt": Timestamp(date: note.createdAt)
        ]
        if let link = note.link { fields["link"] = link }
        try await notes.document(note.id).setData(fields)

        if photo == nil, let url = try? photoURL(for: note) {
            // The user may remove a photo while retrying a failed save.
            try? FileManager.default.removeItem(at: url)
        }
    }

    func photo(for note: BurrowNote) async throws -> UIImage {
        let data = try Data(contentsOf: photoURL(for: note))
        guard let image = UIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
        return image
    }

    static func jpeg(from image: UIImage) -> Data? {
        let longestEdge = max(image.size.width, image.size.height)
        guard longestEdge > 0 else { return nil }
        let scale = min(1, 1600 / longestEdge)
        let size = CGSize(width: max(1, image.size.width * scale),
                          height: max(1, image.size.height * scale))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        let qualities: [CGFloat] = [0.82, 0.64, 0.42]
        for quality in qualities {
            if let data = rendered.jpegData(compressionQuality: quality),
               data.count <= maxPhotoBytes {
                return data
            }
        }
        return nil
    }
}
