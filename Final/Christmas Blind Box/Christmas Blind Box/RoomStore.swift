import Foundation
import Observation

/// All room / photo / open data.
///
/// Phase 1 (now): everything lives on this device in one JSON file,
/// so the app runs without Firebase.
/// Phase 2 (Day 7): replace the bodies marked `// FIREBASE:` with Firestore calls.
/// The views only talk to this class, so they don't need to change.
@MainActor
@Observable
final class RoomStore {
    private(set) var roomTable: [String: Room] = [:]
    private(set) var photoTable: [String: Photo] = [:]
    private(set) var openTable: [String: OpenRecord] = [:]   // key: "openerId_photoId"

    enum StoreError: LocalizedError {
        case notFound, full, emptyCode
        var errorDescription: String? {
            switch self {
            case .notFound: return "No room with that code."
            case .full: return "This room is full (\(Config.maxMembers) people)."
            case .emptyCode: return "Type the 6-character room code."
            }
        }
    }

    init() { load() }

    // MARK: - Reading

    func rooms(for userId: String) -> [Room] {
        roomTable.values
            .filter { room in room.members.contains { $0.id == userId } }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func room(_ id: String) -> Room? { roomTable[id] }

    func photos(in roomId: String) -> [Photo] {
        photoTable.values
            .filter { $0.roomId == roomId }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func waiting(in roomId: String) -> [Photo] {
        photos(in: roomId).filter { $0.door == nil }
    }

    func openers(of photo: Photo) -> [String] {
        openTable.values
            .filter { $0.photoId == photo.id && $0.openerId != photo.uploaderId }
            .sorted { $0.openedAt < $1.openedAt }
            .map(\.openerId)
    }

    func hasOpened(_ userId: String, _ photo: Photo) -> Bool {
        openTable["\(userId)_\(photo.id)"] != nil
    }

    func doorState(room: Room, index: Int, me: String) -> DoorState {
        guard index < room.doors.count, let pid = room.doors[index], let photo = photoTable[pid] else {
            return .empty
        }
        if photo.uploaderId == me { return .mine(photo, openers: openers(of: photo)) }
        return hasOpened(me, photo) ? .opened(photo) : .closed(photo)
    }

    func name(of userId: String, in room: Room) -> String {
        room.members.first { $0.id == userId }?.name ?? "Someone"
    }

    // MARK: - Rooms

    @discardableResult
    func createRoom(name: String, roof: Int, me: Member) -> Room {
        // FIREBASE: check rooms/{code} doesn't exist (getDocument), then setData.
        var code = Self.makeCode()
        while roomTable[code] != nil { code = Self.makeCode() }
        let room = Room(id: code,
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        roof: roof,
                        members: [me],
                        doors: Array(repeating: nil, count: Config.doorCount),
                        createdAt: .now)
        roomTable[code] = room
        save()
        return room
    }

    @discardableResult
    func joinRoom(code: String, me: Member) throws -> Room {
        // FIREBASE: getDocument → check count → updateData(["members": FieldValue.arrayUnion([...])])
        let clean = code.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { throw StoreError.emptyCode }
        guard var room = roomTable[clean] else { throw StoreError.notFound }
        if room.members.contains(where: { $0.id == me.id }) { return room }
        guard room.members.count < Config.maxMembers else { throw StoreError.full }
        room.members.append(me)
        roomTable[clean] = room
        save()
        return room
    }

    func leave(roomId: String, me: String) {
        // FIREBASE: updateData(["members": newList]); delete the room if nobody is left.
        guard var room = roomTable[roomId] else { return }
        room.members.removeAll { $0.id == me }
        if room.members.isEmpty {
            clearRoom(roomId)
            roomTable[roomId] = nil
        } else {
            roomTable[roomId] = room
        }
        save()
    }

    // MARK: - Photos (first come, first placed)

    func addPhoto(roomId: String, imageData: Data, takenAt: Date?, by me: Member) {
        // FIREBASE: do this inside db.runTransaction so two people never get the same door:
        //   read rooms/{code} → pick a random empty door → write room.doors + the photo doc.
        guard var room = roomTable[roomId] else { return }
        var photo = Photo(id: UUID().uuidString, roomId: roomId,
                          uploaderId: me.id, uploaderName: me.name,
                          imageData: imageData, takenAt: takenAt,
                          createdAt: .now, door: nil)
        let emptyDoors = room.doors.indices.filter { room.doors[$0] == nil }
        if let door = emptyDoors.randomElement() {
            room.doors[door] = photo.id
            photo.door = door
        }                                        // else: no empty door → waits in the queue
        photoTable[photo.id] = photo
        roomTable[roomId] = room
        save()
    }

    func deletePhoto(_ photo: Photo) {
        // FIREBASE: query the oldest waiting photo first, then in a transaction:
        //   clear its door, re-check the waiting photo still has door == nil, move it in.
        guard var room = roomTable[photo.roomId] else { return }
        photoTable[photo.id] = nil
        openTable = openTable.filter { $0.value.photoId != photo.id }
        if let door = photo.door {
            room.doors[door] = nil
            if var next = waiting(in: room.id).first {
                next.door = door
                room.doors[door] = next.id
                photoTable[next.id] = next
            }
        }
        roomTable[room.id] = room
        save()
    }

    func open(_ photo: Photo, by me: String) {
        // FIREBASE: setData on rooms/{code}/opens/{me_photoId}
        guard photo.uploaderId != me else { return }       // can't open your own
        let key = "\(me)_\(photo.id)"
        guard openTable[key] == nil else { return }
        openTable[key] = OpenRecord(openerId: me, photoId: photo.id, openedAt: .now)
        save()
    }

    /// Developer: remove every photo and open from a room.
    func clearRoom(_ roomId: String) {
        let ids = Set(photos(in: roomId).map(\.id))
        photoTable = photoTable.filter { !ids.contains($0.key) }
        openTable = openTable.filter { !ids.contains($0.value.photoId) }
        if var room = roomTable[roomId] {
            room.doors = Array(repeating: nil, count: Config.doorCount)
            roomTable[roomId] = room
        }
        save()
    }

    static func makeCode() -> String {
        let letters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")   // no 0/O/1/I
        return String((0..<6).map { _ in letters.randomElement()! })
    }

    // MARK: - Local saving (Phase 1 only — delete when Firestore is connected)

    private struct Snapshot: Codable {
        var rooms: [String: Room]
        var photos: [String: Photo]
        var opens: [String: OpenRecord]
    }

    private var fileURL: URL { URL.documentsDirectory.appending(path: "memory-houses.json") }

    private func save() {
        let snap = Snapshot(rooms: roomTable, photos: photoTable, opens: openTable)
        do {
            try JSONEncoder().encode(snap).write(to: fileURL, options: .atomic)
        } catch {
            print("Save failed:", error)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        roomTable = snap.rooms
        photoTable = snap.photos
        openTable = snap.opens
    }
}
