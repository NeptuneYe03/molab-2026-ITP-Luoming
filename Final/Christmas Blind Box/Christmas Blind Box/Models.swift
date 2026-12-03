import Foundation

enum Config {
    static let doorCount = 20
    static let maxMembers = 8
}

struct Member: Codable, Hashable, Identifiable {
    var id: String
    var name: String
}

/// One shared house. The room code is the id (e.g. "SNOW42").
struct Room: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var roof: Int                 // index into Theme.roofs
    var members: [Member]
    var doors: [String?]          // 20 slots: photo id or nil (empty)
    var createdAt: Date

    var filledCount: Int { doors.compactMap { $0 }.count }
}

struct Photo: Codable, Identifiable, Hashable {
    var id: String
    var roomId: String
    var uploaderId: String
    var uploaderName: String
    var imageData: Data           // small JPEG (~800px). Later: base64 in Firestore
    var takenAt: Date?
    var createdAt: Date
    var door: Int?                // 0–19, or nil = waiting in the queue
}

struct OpenRecord: Codable, Hashable {
    var openerId: String
    var photoId: String
    var openedAt: Date
}

/// What one door looks like for the current person.
enum DoorState: Equatable {
    case empty
    case mine(Photo, openers: [String])   // you added it — you can't open it
    case closed(Photo)                    // a friend added it — tap to open
    case opened(Photo)                    // you already opened it
}
