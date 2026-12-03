import SwiftUI
import PhotosUI
import UIKit

// MARK: - My photos in this room: add, see status, delete

struct MyPhotosSheet: View {
    @Environment(RoomStore.self) private var store
    @Environment(Profile.self) private var profile
    @Environment(\.dismiss) private var dismiss
    let room: Room
    let styles: [DoorStyle]

    @State private var picks: [PhotosPickerItem] = []
    @State private var progress: String?
    @State private var confirmDelete: String?

    private var mine: [Photo] {
        store.photos(in: room.id).filter { $0.uploaderId == profile.id }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("First come, first placed: \(Config.doorCount) doors per room. Extra photos wait in line and move in when a door frees up. Your friends open them — you can’t.")
                        .font(Theme.body(12.5)).foregroundStyle(Color.softInk)
                    if let p = progress {
                        Label(p, systemImage: "hourglass").font(Theme.body(13))
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                        PhotosPicker(selection: $picks, maxSelectionCount: 20, matching: .images) {
                            VStack(spacing: 4) {
                                Image(systemName: "plus").font(.system(size: 24, weight: .light))
                                Text("Add photos").font(Theme.body(11.5))
                            }
                            .foregroundStyle(Color.ink)
                            .frame(maxWidth: .infinity)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(Rectangle().stroke(Color.ink, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        }
                        ForEach(mine) { p in thumb(p) }
                    }
                }
                .padding(20)
            }
            .background(Color.cream.ignoresSafeArea())
            .navigationTitle("Your photos here")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onChange(of: picks) { _, items in
                Task { await upload(items) }
            }
        }
    }

    private func thumb(_ p: Photo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Color.ink
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let ui = ImageCache.image(for: p) { Image(uiImage: ui).resizable().scaledToFill() }
                }
                .clipped()
                .overlay(Rectangle().stroke(Color.ink, lineWidth: 1.5))
                .overlay(alignment: .topTrailing) {
                    Button {
                        if confirmDelete == p.id { store.deletePhoto(p); confirmDelete = nil }
                        else { confirmDelete = p.id }
                    } label: {
                        Text(confirmDelete == p.id ? "Remove?" : "×")
                            .font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 7)
                            .frame(minWidth: 28, minHeight: 28)
                            .background(Capsule().fill(confirmDelete == p.id ? Color.terracotta : Color.cream))
                            .overlay(Capsule().stroke(Color.ink, lineWidth: 1.5))
                    }
                    .foregroundStyle(Color.ink)
                    .padding(3)
                }
            Text(statusTitle(p)).font(Theme.body(10.5).weight(.medium)).foregroundStyle(Color.ink)
            Text(statusDetail(p)).font(Theme.body(10.5)).foregroundStyle(Color.softInk).lineLimit(2)
        }
    }

    private func statusTitle(_ p: Photo) -> String {
        if let d = p.door { return "Door \(styles[d].number)" }
        return "Waiting"
    }

    private func statusDetail(_ p: Photo) -> String {
        if p.door == nil {
            let pos = (store.waiting(in: room.id).firstIndex(of: p) ?? 0) + 1
            return "#\(pos) in line"
        }
        let names = store.openers(of: p).map { store.name(of: $0, in: room) }
        return names.isEmpty ? "Not opened yet" : "Opened by " + names.joined(separator: ", ")
    }

    private func upload(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        for (k, item) in items.enumerated() {
            progress = "Wrapping photos… \(k + 1)/\(items.count)"
            guard let raw = try? await item.loadTransferable(type: Data.self),
                  let jpeg = ImageTools.prepare(raw) else { continue }
            store.addPhoto(roomId: room.id, imageData: jpeg, takenAt: ImageTools.takenDate(raw), by: profile.member)
        }
        progress = nil
        picks = []
    }
}

// MARK: - People in this room, room code, leave, developer tools

struct PeopleSheet: View {
    @Environment(RoomStore.self) private var store
    @Environment(Profile.self) private var profile
    @Environment(\.dismiss) private var dismiss
    let room: Room
    @State private var copied = false
    private var current: Room { store.room(room.id) ?? room }
    @State private var confirmLeave = false

    var body: some View {
        NavigationStack {
            List {
                Section("Room code") {
                    HStack {
                        Text(room.id).font(.system(size: 26, weight: .semibold, design: .monospaced))
                        Spacer()
                        Button(copied ? "Copied" : "Copy") {
                            UIPasteboard.general.string = room.id
                            copied = true
                        }
                    }
                    Text("Send this code to friends. They choose “Join room” and type it in.")
                        .font(Theme.body(12)).foregroundStyle(Color.softInk)
                }
                Section("\(current.members.count) of \(Config.maxMembers) spots taken") {
                    ForEach(current.members) { m in
                        HStack(spacing: 12) {
                            InitialAvatar(name: m.name)
                            Text(m.id == profile.id ? "\(m.name) (you)" : m.name)
                            Spacer()
                            let n = store.photos(in: room.id).filter { $0.uploaderId == m.id }.count
                            Text("\(n) photo\(n == 1 ? "" : "s")").font(Theme.body(12)).foregroundStyle(Color.softInk)
                        }
                    }
                }
                #if DEBUG
                Section {
                    Button("Fill with test photos (from Test Ana & Test Ben)") {
                        store.fillWithSamples(roomId: room.id)
                    }
                    Button("Clear all photos in this room", role: .destructive) {
                        store.clearRoom(room.id)
                    }
                } header: {
                    Text("Developer")
                } footer: {
                    Text("Only in debug builds. Switch who you are in Settings to open the test photos as yourself, or to see your photos from Ana’s side.")
                }
                #endif
                Section {
                    Button(confirmLeave ? "Tap again to leave" : "Leave this room", role: .destructive) {
                        if confirmLeave {
                            store.leave(roomId: room.id, me: profile.id)
                            dismiss()
                        } else {
                            confirmLeave = true
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.cream.ignoresSafeArea())
            .navigationTitle(room.name.isEmpty ? "People" : room.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

// MARK: - Settings: your name + developer identity switcher

struct SettingsSheet: View {
    @Environment(Profile.self) private var profile
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Your name") {
                    TextField("Your name", text: $name)
                    Button("Save") { profile.save(name: name) }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                #if DEBUG
                Section {
                    Text("Now: \(profile.name)").font(Theme.body(13).weight(.medium))
                    Button("Be me (\(profile.realName))") { profile.becomeMe(); name = profile.name }
                        .disabled(!profile.isTestIdentity)
                    Button("Be Test Ana") { profile.become(id: "test-ana", name: "Test Ana"); name = profile.name }
                    Button("Be Test Ben") { profile.become(id: "test-ben", name: "Test Ben"); name = profile.name }
                } header: {
                    Text("Developer · switch identity")
                } footer: {
                    Text("Pretend to be someone else on this phone, so you can test “only open other people’s photos” alone.")
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(Color.cream.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onAppear { name = profile.name }
        }
    }
}
