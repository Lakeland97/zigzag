import Foundation

/// The keys the iOS shell and the engine share. `IOS.BlocksAds` is the shell's existing settings toggle; the engine
/// reads it on a fresh page so ad blocking survives a tab even before the chrome calls the control API.
enum WebPreferenceKey {
    static let pageZoom = "IOS.PageZoom"
    static let contentBlocking = "IOS.BlocksAds"
}

/// Page zoom is a small, bounded preference: 0.5× to 2×, remembered between launches.
enum WebZoom {
    static let range: ClosedRange<Double> = 0.5...2.0
    static let standard: Double = 1.0

    static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return standard }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    static func stored(in defaults: UserDefaults) -> Double {
        // `double(forKey:)` answers 0 for a missing key; that is not a zoom the person chose.
        guard defaults.object(forKey: WebPreferenceKey.pageZoom) != nil else { return standard }
        return clamp(defaults.double(forKey: WebPreferenceKey.pageZoom))
    }

    static func store(_ value: Double, in defaults: UserDefaults) {
        defaults.set(clamp(value), forKey: WebPreferenceKey.pageZoom)
    }
}
