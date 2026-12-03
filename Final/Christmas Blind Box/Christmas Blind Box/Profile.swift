import Foundation
import Observation

/// Who is using the app. No sign-in: a random id + the name you type,
/// saved on this device in UserDefaults.
@MainActor
@Observable
final class Profile {
    private(set) var id: String
    private(set) var name: String

    private var defaults: UserDefaults { .standard }

    var isSet: Bool { !name.isEmpty }
    var member: Member { Member(id: id, name: name) }

    init() {
        let d = UserDefaults.standard
        if let saved = d.string(forKey: "myId") {
            id = saved
        } else {
            let new = UUID().uuidString
            d.set(new, forKey: "myId")
            id = new
        }
        name = d.string(forKey: "myName") ?? ""
    }

    func save(name newName: String) {
        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        name = clean
        defaults.set(clean, forKey: "myName")
        if defaults.string(forKey: "realId") == nil || defaults.string(forKey: "realId") == id {
            defaults.set(clean, forKey: "realName")
        }
    }

    // MARK: Developer: pretend to be someone else (test alone on one phone)

    var realName: String { defaults.string(forKey: "realName") ?? name }
    var isTestIdentity: Bool { id.hasPrefix("test-") }

    func become(id newId: String, name newName: String) {
        if defaults.string(forKey: "realId") == nil {
            defaults.set(id, forKey: "realId")
            defaults.set(name, forKey: "realName")
        }
        id = newId
        name = newName
        defaults.set(newId, forKey: "myId")
        defaults.set(newName, forKey: "myName")
    }

    func becomeMe() {
        guard let realId = defaults.string(forKey: "realId") else { return }
        become(id: realId, name: realName)
    }
}
