import Foundation
import Testing
import KitSDK

@Test func contract() async throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    let stub = """
    #!/bin/sh
    set -eu
    [ "$1 $2 $3 $4" = 'dispatch --json --host mini' ]
    case "$5" in
      hosts) echo '{"mini":{"reachable":true}}';;
      show) echo '{"files":{"status.md":"rendering"}}';;
      say) [ "$(cat)" = 'note' ]; echo '{"delivery":"queued"}';;
      *) grep -q '^## Acceptance' "$5"; grep -q "^base: 'main'" "$5"
         echo '{"name":"sample","host":"mini"}';;
    esac
    """
    try stub.write(to: url, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions:0o700], ofItemAtPath:url.path)
    let c = KitClient(host:"mini", executable:url)
    let host = try await c.inventory()
    #expect(host.reachable)
    let r = try await c.submit(name:"sample",repo:"sandbox",base:"main",body:"## Acceptance\n- Test")
    #expect(r.name == "sample")
    let update = try await c.show("sample")
    #expect(update.files?["status.md"] == "rendering")
    let sent = try await c.say("note",to:"sample")
    #expect(sent.delivery == "queued")
    await #expect(throws: KitError.self) { try await c.show("--bad") }
    await #expect(throws: KitError.self) { try await c.submit(name:"sample",repo:"repo\nextra: bad",body:"## Acceptance") }
}
