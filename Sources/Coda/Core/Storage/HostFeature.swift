import Foundation

/// Local to this installation. Neither enabling a feature nor toggling it back
/// grants a plugin permission, changes its login or rewrites a user's library.
enum HostFeature: String, CaseIterable, Sendable {
    case searchHistory, suggestions, diagnostics, podcastLibrary, podcastQueue
    case shortcuts, exploreFocus, swipeToSkip, returnToTrack, playOnSettle
    case resumeOnReturn, playlistFiles, cueImport, customLatency, customNavigation
    case readingSize, interfaceScale, sourceRename, queueEditing

    var key: String { "settings.host." + rawValue }
    var initial: Bool {
        switch self {
        case .searchHistory, .suggestions, .diagnostics, .shortcuts, .swipeToSkip,
             .playOnSettle, .podcastLibrary, .customLatency, .sourceRename, .queueEditing: true
        default: false
        }
    }

    static var optInExtensions: [HostFeature] {
        allCases.filter { !$0.initial }
    }

    static func resetOptInExtensions(in defaults: UserDefaults = .standard) {
        for feature in optInExtensions {
            defaults.set(false, forKey: feature.key)
        }
    }

    func enabled(in defaults: UserDefaults = .standard) -> Bool {
        (defaults.object(forKey: key) as? Bool) ?? initial
    }
}

/// A brief loss of focus (for example opening Control Center) isn't a return
/// from the background. A real background transition can be consumed only once.
struct ForegroundResumeGate {
    private var wasInBackground = false

    mutating func background() { wasInBackground = true }
    mutating func becameActive(enabled: Bool) -> Bool {
        defer { wasInBackground = false }
        return wasInBackground && enabled
    }
}

enum NavigationPreferences {
    static let launchKey = "settings.navigation.launch"
    static let orderKey = "settings.navigation.order"
    static let standard = "home,search,library"

    private static func tab(from raw: String) -> IOSTab? {
        switch raw {
        case "home": return .home
        case "explore": return .explore
        case "search": return .search
        case "library": return .library
        default: return nil
        }
    }

    static func tabs(_ raw: String) -> [IOSTab] {
        let tabs = raw.components(separatedBy: ",").compactMap(tab(from:))
        guard tabs.count == 3, Set(tabs).count == 3 else { return [.home, .search, .library] }
        return tabs
    }

    static func launch(in defaults: UserDefaults = .standard) -> IOSTab {
        guard HostFeature.customNavigation.enabled(in: defaults) else { return .home }
        return defaults.string(forKey: launchKey).flatMap(tab(from:)) ?? .home
    }
}
