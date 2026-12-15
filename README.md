# Kit SDK for Swift

Source-available evaluation draft for macOS 14+. Production use and shipping
require a separate written license. See LICENSE. This package contains no app code.

Add the local SwiftPM dependency .package(path: "../kit-swift") and product
.product(name: "KitSDK", package: "kit-swift"). Run swift test for the offline contract.

```swift
import KitSDK
let kit = KitClient(host: "mini")
let host = try await kit.inventory()
if host.reachable {
    let update = try await kit.show("example-review")
    print(update.files?["status.md"] ?? "No status")
}
```

KitClient uses Foundation Process with argument arrays and Kit dispatch JSON.
Install a configured hev at ~/.local/bin/hev or pass an absolute executable URL.
The installed CLI owns daemon connectivity and authentication. No shell,
embedded Go runtime or daemon credentials are required by the client.
Use submit(name:repo:base:body:) with a unique lowercase run name and a body
containing ## Acceptance. Use say(_:to:) for notes on an active order.
A transport error can occur after admission. Check show before resubmitting.
