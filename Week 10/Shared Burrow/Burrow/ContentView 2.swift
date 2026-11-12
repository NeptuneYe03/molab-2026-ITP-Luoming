import Foundation
import SwiftUI
import UIKit

@MainActor
struct ContentView: View {
    private enum Space: String, CaseIterable {
        case personal = "My Burrow"
        case shared = "Shared Burrow"
    }

    @State private var space: Space = .personal
    @State private var notebook: BurrowNotebook?
    @State private var signInError: String?
    @State private var signInAttempt = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Burrow space", selection: $space) {
                    ForEach(Space.allCases, id: \.self) { space in
                        Text(space.rawValue).tag(space)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if let notebook {
                    switch space {
                    case .personal:
                        PersonalBurrowView(notebook: notebook)
                    case .shared:
                        SharedBurrowView(uid: notebook.uid)
                    }
                } else if let signInError {
                    ContentUnavailableView {
                        Label("Couldn’t sign in", systemImage: "person.crop.circle.badge.exclamationmark")
                    } description: {
                        Text(signInError)
                    } actions: {
                        Button("Retry") { signInAttempt += 1 }
                    }
                } else {
                    ProgressView("Opening Burrow…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(space.rawValue)
        }
        .task(id: signInAttempt) {
            guard notebook == nil else { return }
            signInError = nil
            do {
                notebook = try await BurrowNotebook.open()
            } catch {
                if !Task.isCancelled { signInError = error.localizedDescription }
            }
        }
    }
}

@MainActor
private struct PersonalBurrowView: View {
    let notebook: BurrowNotebook
    @State private var notes: [BurrowNote] = []
    @State private var showingComposer = false
    @State private var loading = false
    @State private var loadError: String?

    var body: some View {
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
            } else {
                List(notes) { note in
                    NoteCard(note: note, notebook: notebook)
                }
                .listStyle(.insetGrouped)
                .refreshable { await reload() }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New note", systemImage: "plus") { showingComposer = true }
                    .labelStyle(.iconOnly)
                    .disabled(loading)
            }
        }
        .sheet(isPresented: $showingComposer) {
            BurrowComposer { note, photo in
                try await notebook.save(note, photo: photo)
                notes.removeAll { $0.id == note.id }
                notes.insert(note, at: 0)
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

    private func reload() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            notes = try await notebook.load()
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }
}

@MainActor
struct NoteCard: View {
    let note: BurrowNote
    var notebook: BurrowNotebook? = nil
    @State private var image: UIImage?
    @State private var photoFailed = false
    @State private var photoAttempt = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if note.hasPhoto, notebook != nil {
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
            guard note.hasPhoto, image == nil, let notebook else { return }
            photoFailed = false
            do {
                image = try await notebook.photo(for: note)
            } catch {
                if !Task.isCancelled { photoFailed = true }
            }
        }
    }
}
