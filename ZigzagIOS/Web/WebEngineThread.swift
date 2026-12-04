import Foundation

/// KVO and a few WebKit completions arrive on whatever thread changed the value. Everything the page owns is main
/// actor state, so callbacks use this to hop once — without a task when they are already on the main thread.
enum WebEngineThread {
    static func onMain(_ work: @escaping @MainActor () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                work()
            }
        } else {
            Task { @MainActor in
                work()
            }
        }
    }
}
