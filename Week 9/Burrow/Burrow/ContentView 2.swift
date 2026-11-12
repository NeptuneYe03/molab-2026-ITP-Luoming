import Foundation
import SwiftUI
import UIKit

struct ContentView: View {
    @State private var notebook: BurrowNotebook?
    @State private var notes: [BurrowNote] = []
    @State private var showingComposer = false
    @State private var loading = false
    @State private var loadError: String?

    var body: some View {
        NavigationStack {
            Group {
                if loading && notes.isEmpty {
                    ProgressView("Opening your notebook…")
                } else if let loadError, notes.isEmpty {
                    ContentUnavailableView {
                        Label("Couldn’t open your notebook", systemImage: "icloud.slash")
                    } description: {
                        Text(loadError)
                    } actions: {
                        Button("Retry") { Task { await reload() } }
                    }
                } else if notes.isEmpty {
                    ContentUnavailableView(
                        "Your notebook is empty", systemImage: "book.closed",
                        description: Text("Save a thought, a photo, or a link.")
                    )
                } else if let notebook {
                    List(notes) { note in
                        NoteCard(note: note, notebook: notebook)
                    }
                    .listStyle(.insetGrouped)
                    .refreshable { await reload() }
                }
            }
            .navigationTitle("My Burrow")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New note", systemImage: "plus") { showingComposer = true }
                        .labelStyle(.iconOnly)
                        .disabled(notebook == nil || loading)
                }
            }
            .sheet(isPresented: $showingComposer) {
                if let notebook {
                    BurrowComposer { note, photo in
                        try await notebook.save(note, photo: photo)
                        notes.removeAll { $0.id == note.id }
                        notes.insert(note, at: 0)
                    }
                }
            }
            .task { await reload() }
            .safeAreaInset(edge: .bottom) {
                if let loadError, !notes.isEmpty {
                    Text(loadError)
                        .font(.footnote)
                        .padding(8)
                        .background(.regularMaterial)
                }
            }
        }
    }

    private func reload() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let activeNotebook: BurrowNotebook
            if let notebook { activeNotebook = notebook }
            else { activeNotebook = try await BurrowNotebook.open() }
            let fetchedNotes = try await activeNotebook.load()
            notebook = activeNotebook
            notes = fetchedNotes
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }
}

private struct NoteCard: View {
    let note: BurrowNote
    let notebook: BurrowNotebook
    @State private var image: UIImage?
    @State private var photoFailed = false
    @State private var photoAttempt = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if note.hasPhoto {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 240)
                        .clipShape(.rect(cornerRadius: 12))
                        .accessibilityLabel("Attached photo")
                } else if photoFailed {
                    Button("Retry photo", systemImage: "arrow.clockwise") {
                        photoAttempt += 1
                    }
                } else {
                    ProgressView("Loading photo…")
                }
            }

            if !note.text.isEmpty { Text(note.text) }

            if let url = note.bookmarkURL {
                Link(destination: url) {
                    HStack(spacing: 12) {
                        Image(systemName: "bookmark.fill")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(url.host ?? url.absoluteString).font(.headline)
                            Text(url.absoluteString)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.caption)
                    }
                    .padding(12)
                    .background(Color.accentColor.opacity(0.10), in: .rect(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }

            Text(note.createdAt, style: .date)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
        .task(id: photoAttempt) {
            guard note.hasPhoto, image == nil else { return }
            photoFailed = false
            do {
                image = try await notebook.photo(for: note)
            } catch {
                if !Task.isCancelled { photoFailed = true }
            }
        }
    }
}
