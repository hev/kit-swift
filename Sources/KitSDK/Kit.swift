import Foundation

public struct KitError: LocalizedError, Sendable {
    public let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

public struct Host: Decodable, Sendable {
    public let reachable: Bool
    public let rows: [Run]?
    public struct Run: Decodable, Sendable {
        public let name: String
        public let state: String?
    }
}

public struct Receipt: Decodable, Sendable {
    public let name: String
    public let host: String
}

public struct Update: Decodable, Sendable {
    public let files: [String:String]?
    public let message: String?
    public let delivery: String?
}

public struct KitClient: Sendable {
    public let executable: URL
    public let host: String
    public let workspace: String?

    public init(host: String, workspace: String? = nil, executable: URL? = nil) {
        self.host = host
        self.workspace = workspace
        self.executable = executable ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".local/bin/hev")
    }

    private func checked(_ value: String) throws -> String {
        guard value.range(of: #"^[a-zA-Z0-9][a-zA-Z0-9._-]*\z"#, options: .regularExpression) != nil,
              !value.contains("..") else { throw KitError("Invalid Kit identifier.") }
        return value
    }

    private func call<T: Decodable & Sendable>(_ args: [String], input: Data? = nil) async throws -> T {
        let flags = try ["dispatch","--json","--host",checked(host)] +
            (workspace.map { ["--workspace", $0] } ?? [])
        return try await Task.detached {
            let task = Process(), output = Pipe()
            task.executableURL = executable
            task.arguments = flags + args
            task.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
            task.standardOutput = output
            task.standardError = FileHandle.nullDevice
            task.standardInput = FileHandle.nullDevice
            var temp: URL?
            defer { if let temp { try? FileManager.default.removeItem(at: temp) } }
            if let input {
                let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                guard FileManager.default.createFile(atPath: file.path, contents: input,
                                                       attributes: [.posixPermissions: 0o600])
                else { throw KitError("Cannot stage Kit input.") }
                temp = file
                task.standardInput = try FileHandle(forReadingFrom: file)
            }
            try task.run()
            let timeout = DispatchWorkItem { if task.isRunning { task.terminate() } }
            DispatchQueue.global().asyncAfter(deadline: .now()+45, execute: timeout)
            defer { timeout.cancel() }
            let data = output.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            guard task.terminationStatus == 0 else {
                throw KitError("Kit request failed. Check host and run status before retrying.")
            }
            return try JSONDecoder().decode(T.self, from: data)
        }.value
    }

    public func inventory() async throws -> Host {
        let result: [String:Host] = try await call(["hosts"])
        guard let item = result[host] else { throw KitError("Missing Kit host.") }
        return item
    }

    public func show(_ name: String) async throws -> Update {
        try await call(["show",checked(name)])
    }

    public func say(_ message: String, to name: String) async throws -> Update {
        try await call(["say",checked(name),"-"], input: Data(message.utf8))
    }

    public func submit(name: String, repo: String, base: String? = nil, body: String) async throws -> Receipt {
        guard name.range(of: #"^[a-z0-9][a-z0-9-]*\z"#, options: .regularExpression) != nil,
              !name.hasPrefix("o-"), body.components(separatedBy: .newlines).contains("## Acceptance")
        else { throw KitError("Provide a valid run name and an Acceptance section.") }
        var header = try "---\nname: '\(name)'\nhost: '\(checked(host))'\nrepo: '\(checked(repo))'\n"
        if let base {
            for part in base.components(separatedBy: "/") { _ = try checked(part) }
            header += "base: '\(base)'\n"
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".md")
        guard FileManager.default.createFile(atPath: file.path, contents: Data((header+"---\n"+body+"\n").utf8),
                                              attributes: [.posixPermissions: 0o600])
        else { throw KitError("Cannot stage Kit order.") }
        defer { try? FileManager.default.removeItem(at: file) }
        let receipt: Receipt = try await call([file.path])
        guard receipt.name == name, receipt.host == host else { throw KitError("Unexpected receipt.") }
        return receipt
    }
}
