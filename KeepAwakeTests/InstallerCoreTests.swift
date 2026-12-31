import CryptoKit
import XCTest

final class InstallerCoreTests: XCTestCase {
    private let key = Curve25519.Signing.PrivateKey()
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("release"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    func test_installs_a_signed_release_over_an_old_copy() async throws {
        try publish(bundleID: InstallerCore.bundleID, version: "1.0.0")
        _ = try await install()
        try publish(bundleID: InstallerCore.bundleID, version: "1.0.1")

        let app = try await install()

        let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        XCTAssertEqual(info?["CFBundleShortVersionString"] as? String, "1.0.1")
    }

    func test_rejects_a_changed_download() async throws {
        try publish(bundleID: InstallerCore.bundleID, version: "1.0.0")
        let zip = root.appendingPathComponent("release/KeepAwake-macOS.zip")
        try (Data(contentsOf: zip) + Data([0])).write(to: zip)

        await assertFails(.signature)
    }

    func test_rejects_a_different_app() async throws {
        try publish(bundleID: "com.example.other", version: "1.0.0")

        await assertFails(.archive)
    }

    func test_reports_a_missing_release() async {
        await assertFails(.download)
    }

    // MARK: - Helpers

    private var publicKey: String { key.publicKey.rawRepresentation.base64EncodedString() }

    private func install() async throws -> URL {
        try await InstallerCore.install(
            from: root.appendingPathComponent("release"),
            publicKey: publicKey,
            into: root.appendingPathComponent("Applications")
        )
    }

    private func assertFails(_ expected: InstallError, line: UInt = #line) async {
        do {
            _ = try await install()
            XCTFail("installed", line: line)
        } catch {
            XCTAssertEqual(error as? InstallError, expected, line: line)
        }
        let target = root.appendingPathComponent("Applications/KeepAwake.app")
        XCTAssertFalse(FileManager.default.fileExists(atPath: target.path), line: line)
    }

    private func publish(bundleID: String, version: String) throws {
        let app = root.appendingPathComponent("build-\(version)/KeepAwake.app")
        try FileManager.default.createDirectory(at: app.appendingPathComponent("Contents"), withIntermediateDirectories: true)
        let info: NSDictionary = ["CFBundleIdentifier": bundleID, "CFBundleShortVersionString": version]
        try info.write(to: app.appendingPathComponent("Contents/Info.plist"))

        let zip = root.appendingPathComponent("release/KeepAwake-macOS.zip")
        try? FileManager.default.removeItem(at: zip)
        let ditto = try Process.run(URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", "--keepParent", app.path, zip.path])
        ditto.waitUntilExit()
        let signature = try key.signature(for: Data(contentsOf: zip)).base64EncodedString()
        try Data(signature.utf8).write(to: root.appendingPathComponent("release/KeepAwake-macOS.zip.sig"))
    }
}
