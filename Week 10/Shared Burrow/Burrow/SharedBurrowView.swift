import FirebaseFirestore
import Foundation
import SwiftUI
import UIKit

@MainActor
struct SharedBurrowView: View {
    let uid: String

    @State private var notes: [BurrowNote] = []
    @State private var connected = false
    @State private var loadError: String?
    @State private var connectionAttempt = 0
    @State private var showingComposer = false
    @State private var copiedID = false

    private var collection: CollectionReference {
        Firestore.firestore().collection("sharedBurrows").document("week10").collection("notes")
    }

    var body: some View {
        Group {
            if let loadError {
                ContentUnavailableView {
                    Label("Couldn’t open Shared Burrow", systemImage: "person.2.slash")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("Retry") { connectionAttempt += 1 }
                }
            } else if !connected {
                ProgressView("Connecting to Shared Burrow…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if notes.isEmpty {
                ContentUnavailableView(
                    "No shared notes yet", systemImage: "person.2",
                    description: Text("Add a thought or a bookmark for everyone in this space.")
                )
            } else {
                List(notes) { note in
                    NoteCard(note: note)
                }
                .listStyle(.insetGrouped)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New shared note", systemImage: "plus") { showingComposer = true }
                    .labelStyle(.iconOnly)
                    .disabled(!connected)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button(copiedID ? "Member ID copied" : "Copy my member ID", systemImage: "person.crop.circle") {
                UIPasteboard.general.string = uid
                copiedID = true
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial)
        }
        .sheet(isPresented: $showingComposer) {
            BurrowComposer(allowsPhotos: false) { note, _ in
                try await save(note)
            }
        }
        .task(id: connectionAttempt) { await listen() }
    }

    private func listen() async {
        notes = []
        connected = false
        loadError = nil

        let (updates, continuation) = AsyncThrowingStream<[BurrowNote], Error>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )
        let listener = collection.order(by: "createdAt", descending: true)
            .addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error {
                    continuation.finish(throwing: error)
                    return
                }
                // Wait for the server to authorize this member before showing any notes.
                guard let snapshot, !snapshot.metadata.isFromCache else { return }
                do {
                    let notes = try snapshot.documents.map { try $0.data(as: BurrowNote.self) }
                    continuation.yield(notes)
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        defer { listener.remove() }

        do {
            for try await updatedNotes in updates {
                guard !Task.isCancelled else { return }
                notes = updatedNotes
                connected = true
            }
        } catch {
            guard !Task.isCancelled else { return }
            connected = false
            notes = []
            let firestoreError = error as NSError
            if firestoreError.domain == FirestoreErrorDomain,
               firestoreError.code == FirestoreErrorCode.permissionDenied.rawValue {
                loadError = "Ask the space owner to add your member ID in Firestore, then tap Retry."
            } else {
                loadError = error.localizedDescription
            }
        }
    }

    private func save(_ note: BurrowNote) async throws {
        var fields: [String: Any] = [
            "id": note.id,
            "authorUID": uid,
            "text": note.text,
            "hasPhoto": false,
            "createdAt": Timestamp(date: note.createdAt)
        ]
        if let link = note.link { fields["link"] = link }
        try await collection.document(note.id).setData(fields)
    }
}
