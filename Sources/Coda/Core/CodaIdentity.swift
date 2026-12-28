import Foundation

/// All persistent state is scoped to an installation's product identity.
/// Unit-test executables do not carry our Info.plist, so they use the release namespace.
enum CodaIdentity {
    static let releaseBundleIdentifier = "wow.caicai.coda"
    static let developmentBundleIdentifier = releaseBundleIdentifier + ".dev"

    static func namespace(for bundleIdentifier: String?) -> String {
        bundleIdentifier == developmentBundleIdentifier ? developmentBundleIdentifier : releaseBundleIdentifier
    }

    static var namespace: String { namespace(for: Bundle.main.bundleIdentifier) }
    /// Development builds may carry a suffixed identifier (`.dev2` on devices);
    /// all of them share one folder, apart from the release app's.
    static func syncDirectoryName(for bundleIdentifier: String?) -> String {
        bundleIdentifier?.hasPrefix(developmentBundleIdentifier) == true ? "Coda Dev" : "Coda"
    }
    static var syncDirectoryName: String { syncDirectoryName(for: Bundle.main.bundleIdentifier) }
    static func keychainService(_ purpose: String) -> String { namespace + "." + purpose }
    static var isRunningUnderUnitTests: Bool {
        let env = ProcessInfo.processInfo.environment
        if env["XCTestConfigurationFilePath"] != nil
            || env["XCTestBundlePath"] != nil
            || env["SWIFT_TESTING_ENABLED"] != nil { return true }
        let processName = ProcessInfo.processInfo.processName.lowercased()
        if processName.contains("swiftpm-testing-helper") || processName.contains("xctest") || processName.contains("codapackagetests") { return true }
        return Bundle.main.bundlePath.hasSuffix(".xctest")
    }

    static var releaseRepository: String {
        Bundle.main.object(forInfoDictionaryKey: "CodaReleaseRepository") as? String ?? "qiangnanbie/Coda-Public"
    }
}
