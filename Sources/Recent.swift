import Foundation

struct RecentReply: Codable, Equatable, Identifiable {
    let id: UUID
    let text: String
    let date: Date

    init(text: String, at date: Date = Date()) {
        id = UUID()
        self.text = text
        self.date = date
    }
}

/// Only submitted text and timestamps go to disk. Audio stays in the playback session.
struct RecentStore {
    static let limit = 50
    static var local: RecentStore {
        let home = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return RecentStore(file: home.appendingPathComponent("io.github.twonly.SkyTalk/recent.json"))
    }
    let file: URL

    func load() throws -> [RecentReply] {
        do {
            let data = try Data(contentsOf: file)
            let entries = try JSONDecoder().decode([RecentReply].self, from: data)
            var seen = Set<UUID>()
            return Array(entries.filter { item in
                (try? Reply.checked(item.text)) == item.text && seen.insert(item.id).inserted
            }.prefix(Self.limit))
        } catch let e as CocoaError where e.code == .fileReadNoSuchFile {
            return []
        }
    }

    func save(_ entries: [RecentReply]) throws {
        let fs = FileManager.default
        if entries.isEmpty {
            var isDirectory: ObjCBool = false
            guard fs.fileExists(atPath: file.path, isDirectory: &isDirectory) else { return }
            guard !isDirectory.boolValue else { throw CocoaError(.fileWriteUnknown) }
            try fs.removeItem(at: file)
            return
        }
        var folder = file.deletingLastPathComponent()
        try fs.createDirectory(at: folder, withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        try fs.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try? folder.setResourceValues(flags)
        let safe = try entries.prefix(Self.limit).map { item in
            _ = try Reply.checked(item.text)
            return item
        }
        try JSONEncoder().encode(safe).write(to: file, options: .atomic)
        try fs.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}
