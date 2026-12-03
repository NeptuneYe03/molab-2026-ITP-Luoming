import SwiftUI
import UIKit

// MARK: - First launch: type your name

struct NameView: View {
    @Environment(Profile.self) private var profile
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Memory\nHouses")
                .font(Theme.title(44))
                .foregroundStyle(Color.ink)
            Text("Share a house with your closest friends. Everyone hides photos behind its doors — and you can only open theirs.")
                .font(Theme.body(15))
                .foregroundStyle(Color.softInk)
            Text("What should friends call you?")
                .font(Theme.body(13).weight(.medium))
                .padding(.top, 20)
            TextField("Your name", text: $name)
                .font(Theme.body(17))
                .textInputAutocapitalization(.words)
                .submitLabel(.continue)
                .focused($focused)
                .onSubmit(save)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.polaroid))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.ink, lineWidth: 1.5))
            Button(action: save) {
                Text("Continue").frame(maxWidth: .infinity)
            }
            .buttonStyle(PillButtonStyle(filled: true))
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.cream.ignoresSafeArea())
        .onAppear { focused = true }
    }

    private func save() { profile.save(name: name) }
}

// MARK: - Home: swipe between rooms

struct HomeView: View {
    @Environment(RoomStore.self) private var store
    @Environment(Profile.self) private var profile
    @State private var page = "new"
    @State private var card: CardInfo?
    @State private var showSettings = false

    var body: some View {
        let rooms = store.rooms(for: profile.id)
        VStack(spacing: 0) {
            topBar
            TabView(selection: $page) {
                ForEach(rooms) { room in
                    RoomPage(room: room, card: $card).tag(room.id)
                }
                BuildJoinPage { id in withAnimation { page = id } }
                    .tag("new")
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
        }
        .background(Color.cream.ignoresSafeArea())
        .overlay {
            if let c = card {
                PhotoCardView(info: c) { withAnimation(.easeOut(duration: 0.2)) { card = nil } }
                    .transition(.opacity)
            }
        }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .onAppear { page = rooms.first?.id ?? "new" }
        .onChange(of: profile.id) { _, _ in
            page = store.rooms(for: profile.id).first?.id ?? "new"
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "star.fill")
                .font(.system(size: 10))
                .foregroundStyle(Color.mustard)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.lilac))
                .overlay(Circle().stroke(Color.ink, lineWidth: 1.5))
            Text("memory houses").font(Theme.body(12).weight(.medium))
            Text(profile.name).font(Theme.body(12)).foregroundStyle(Color.softInk)
            if profile.isTestIdentity {
                Text("TEST").font(.system(size: 9, weight: .bold))
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(Capsule().fill(Color.mustard))
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape").font(.system(size: 17))
                    .frame(width: 44, height: 44)
            }
            .foregroundStyle(Color.ink)
            .accessibilityLabel("Settings")
        }
        .padding(.leading, 20).padding(.trailing, 8)
        .foregroundStyle(Color.ink)
    }
}

// MARK: - One room (one house)

struct RoomPage: View {
    @Environment(RoomStore.self) private var store
    @Environment(Profile.self) private var profile
    let room: Room
    @Binding var card: CardInfo?
    @State private var showPhotos = false
    @State private var showPeople = false
    @State private var toast: String?

    private var styles: [DoorStyle] { DoorLayout.styles(for: room.id) }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { geo in
                let roofH = min(110, max(64, geo.size.height * 0.19))
                ZStack(alignment: .topLeading) {
                    HouseDrawing(roofHeight: roofH, roofColor: Theme.roofs[room.roof % Theme.roofs.count])
                    DoorGridLayout {
                        ForEach(0..<Config.doorCount, id: \.self) { i in
                            Button { tap(i) } label: {
                                DoorView(style: styles[i],
                                         state: store.doorState(room: room, index: i, me: profile.id))
                            }
                            .buttonStyle(.plain)
                            .gridSpan(DoorLayout.spans[i])
                        }
                    }
                    .padding(EdgeInsets(top: roofH + 6, leading: 15, bottom: 16, trailing: 15))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)

            HStack(spacing: 10) {
                Button { showPhotos = true } label: {
                    Label("My photos", systemImage: "camera").frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle())
                Button(action: surprise) {
                    Label("Surprise me", systemImage: "gift").frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle(filled: true))
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 44)   // room for the page dots
        }
        .overlay(alignment: .bottom) {
            if let t = toast { ToastView(text: t).padding(.bottom, 110) }
        }
        .sheet(isPresented: $showPhotos) { MyPhotosSheet(room: room, styles: styles) }
        .sheet(isPresented: $showPeople) { PeopleSheet(room: room) }
    }

    // MARK: header

    private var header: some View {
        let waiting = store.waiting(in: room.id).count
        let filled = room.filledCount
        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.title(24)).foregroundStyle(Color.ink)
                    .lineLimit(2).minimumScaleFactor(0.8)
                Text("\(filled)/\(Config.doorCount) doors filled · \(Config.doorCount - filled) empty"
                     + (waiting > 0 ? " · \(waiting) waiting" : ""))
                    .font(Theme.body(11.5)).foregroundStyle(Color.softInk)
            }
            Spacer(minLength: 0)
            Button { showPeople = true } label: {
                HStack(spacing: -8) {
                    ForEach(room.members.prefix(5)) { m in InitialAvatar(name: m.name) }
                    Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.cream))
                        .overlay(Circle().stroke(Color.ink, lineWidth: 1.5))
                }
                .frame(minHeight: 44)
            }
            .foregroundStyle(Color.ink)
            .accessibilityLabel("People in this room")
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }

    private var title: String {
        if !room.name.isEmpty { return room.name }
        let others = room.members.filter { $0.id != profile.id }.map { $0.name.components(separatedBy: " ").first ?? $0.name }
        return others.isEmpty ? "Just you, for now" : others.joined(separator: ", ") + " & you"
    }

    // MARK: actions

    private func tap(_ i: Int) {
        let number = styles[i].number
        switch store.doorState(room: room, index: i, me: profile.id) {
        case .empty:
            showPhotos = true
        case .mine(let p, let openers):
            let names = openers.map { store.name(of: $0, in: room) }
            card = CardInfo(image: ImageCache.image(for: p), who: profile.name, title: "Your photo",
                            subtitle: (names.isEmpty ? "Nobody has opened it yet" : "Opened by " + names.joined(separator: ", "))
                            + " · Door no. \(number)")
        case .closed(let p):
            store.open(p, by: profile.id)
            Task {
                try? await Task.sleep(for: .milliseconds(550))   // let the lid flip first
                reveal(p, number: number)
            }
        case .opened(let p):
            reveal(p, number: number)
        }
    }

    private func reveal(_ p: Photo, number: Int) {
        let date = p.takenAt?.formatted(date: .abbreviated, time: .omitted) ?? "One winter, years ago"
        card = CardInfo(image: ImageCache.image(for: p), who: p.uploaderName,
                        title: "from \(p.uploaderName)", subtitle: "\(date) · Door no. \(number)")
    }

    private func surprise() {
        let closed = (0..<Config.doorCount).filter {
            if case .closed = store.doorState(room: room, index: $0, me: profile.id) { return true }
            return false
        }
        if let i = closed.randomElement() {
            tap(i)
        } else {
            say("Nothing left to open here — ask friends to add more")
        }
    }

    private func say(_ text: String) {
        withAnimation { toast = text }
        Task {
            try? await Task.sleep(for: .seconds(2.6))
            withAnimation { if toast == text { toast = nil } }
        }
    }
}

// MARK: - Last page: build or join a room

struct BuildJoinPage: View {
    @Environment(RoomStore.self) private var store
    @Environment(Profile.self) private var profile
    var onEnter: (String) -> Void
    @State private var name = ""
    @State private var roof = 0
    @State private var code = ""
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Build a house\nfor your people").font(Theme.title(30)).foregroundStyle(Color.ink)
                Text("One house per circle — your two best friends, the cousins, the old roommates.")
                    .font(Theme.body(13)).foregroundStyle(Color.softInk)

                field("Room name (optional)", text: $name)
                HStack(spacing: 10) {
                    ForEach(Theme.roofs.indices, id: \.self) { i in
                        Button { roof = i } label: {
                            Circle().fill(Theme.roofs[i])
                                .frame(width: 40, height: 40)
                                .overlay(Circle().stroke(Color.ink, lineWidth: 1.5))
                                .padding(3)
                                .overlay(Circle().stroke(Color.ink, lineWidth: roof == i ? 1.5 : 0))
                        }
                        .accessibilityLabel("Roof colour \(i + 1)")
                    }
                }
                Button {
                    let r = store.createRoom(name: name, roof: roof, me: profile.member)
                    name = ""
                    onEnter(r.id)
                } label: { Text("Build a room").frame(maxWidth: .infinity) }
                .buttonStyle(PillButtonStyle(filled: true))

                Divider().overlay(Color.ink).padding(.vertical, 10)

                Text("Got a code from a friend?").font(Theme.title(22)).foregroundStyle(Color.ink)
                field("Room code, e.g. SNOW42", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                if let e = error {
                    Text(e).font(Theme.body(12)).foregroundStyle(Color.terracotta)
                }
                Button {
                    do {
                        let r = try store.joinRoom(code: code, me: profile.member)
                        code = ""; error = nil
                        onEnter(r.id)
                    } catch { self.error = error.localizedDescription }
                } label: { Text("Join room").frame(maxWidth: .infinity) }
                .buttonStyle(PillButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 60)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func field(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .font(Theme.body(16))
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.polaroid))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.ink, lineWidth: 1.5))
    }
}
