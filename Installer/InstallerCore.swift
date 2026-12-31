import AppKit
import CryptoKit
import Foundation

enum InstallError: LocalizedError {
    case download, signature, archive, stillRunning

    var errorDescription: String? {
        switch self {
        case .download: "The download failed. Check your internet connection and try again."
        case .signature: "The download is not signed by KeepAwake. Nothing was installed."
        case .archive: "The download does not contain KeepAwake. Nothing was installed."
        case .stillRunning: "Quit KeepAwake, then try again."
        }
    }
}

/// Downloads a release, checks its EdDSA signature and copies the app into place.
/// The signature is the one Sparkle's `sign_update` makes, so one key covers both.
enum InstallerCore {
    static let appName = "KeepAwake.app"
    static let bundleID = "com.adhamhaithameid.keepawake"
    static let releases = URL(string: "https://github.com/adhamhaithameid/KeepAwake/releases/latest/download/")!

    static func install(from base: URL, publicKey: String, into folder: URL) async throws -> URL {
        let zip = try await fetch(base.appendingPathComponent("KeepAwake-macOS.zip"))
        let signature = try await fetch(base.appendingPathComponent("KeepAwake-macOS.zip.sig"))
        guard isValid(zip, signature: String(decoding: signature, as: UTF8.self), publicKey: publicKey) else {
            throw InstallError.signature
        }
        return try unpack(zip, into: folder)
    }

    static func isValid(_ data: Data, signature: String, publicKey: String) -> Bool {
        guard let signature = Data(base64Encoded: signature.trimmingCharacters(in: .whitespacesAndNewlines)),
              let rawKey = Data(base64Encoded: publicKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: rawKey) else { return false }
        return key.isValidSignature(signature, for: data)
    }

    /// /Applications when this user may write there, else ~/Applications.
    static var destination: URL {
        let shared = URL(fileURLWithPath: "/Applications", isDirectory: true)
        if FileManager.default.isWritableFile(atPath: shared.path) { return shared }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
    }

    private static func fetch(_ url: URL) async throws -> Data {
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse).map({ $0.statusCode == 200 }) ?? url.isFileURL else {
            throw InstallError.download
        }
        return data
    }

    private static func unpack(_ zip: Data, into folder: URL) throws -> URL {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        // Same volume as the destination, so the final swap is atomic.
        let work = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? files.removeItem(at: work) }

        let archive = work.appendingPathComponent("download.zip")
        try zip.write(to: archive)
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-x", "-k", archive.path, work.path]
        try ditto.run()
        ditto.waitUntilExit()

        let staged = work.appendingPathComponent(appName)
        guard ditto.terminationStatus == 0, Bundle(url: staged)?.bundleIdentifier == bundleID else {
            throw InstallError.archive
        }

        let target = folder.appendingPathComponent(appName)
        if files.fileExists(atPath: target.path) {
            _ = try files.replaceItemAt(target, withItemAt: staged)
        } else {
            try files.moveItem(at: staged, to: target)
        }
        return target
    }

    /// Asks a running copy to quit. The app may ask the user first.
    @MainActor
    static func quitRunningApp() async throws {
        let running = { NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) }
        running().forEach { $0.terminate() }
        for _ in 0..<150 where !running().isEmpty {
            try await Task.sleep(for: .milliseconds(100))
        }
        guard running().isEmpty else { throw InstallError.stillRunning }
    }
}
