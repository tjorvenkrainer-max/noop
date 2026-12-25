#if os(iOS)
import AppIntents
import Foundation

/// Takes Apple Watch data out of a Shortcut, for installs that cannot carry the HealthKit entitlement.
/// Quiet on success, because it is meant to run every time NOOP is opened; a failure is shown by Shortcuts.
struct ImportWatchDataIntent: AppIntent {
    static var title: LocalizedStringResource = "Import Watch Data"
    static var description = IntentDescription("Adds Apple Watch data from Apple Health to NOOP. One sample per line: type;value;start;end")
    static var openAppWhenRun = false

    @Parameter(title: "Data")
    var data: String

    static var parameterSummary: some ParameterSummary {
        Summary("Import Watch data from \(\.$data)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        // Opening NOOP is the trigger, so on a cold start this can run a moment before the app is ready.
        for _ in 0..<20 where AppModel.shared == nil { try await Task.sleep(nanoseconds: 250_000_000) }
        guard let model = AppModel.shared, let store = await model.repo.storeHandle() else {
            throw Failure(text: String(localized: "NOOP is not ready yet. Open NOOP and run the shortcut again."))
        }
        do {
            let summary = try await WatchShortcutImport.run(data, store: store)
            await model.repo.reloadAfterWatchImport()
            return .result(value: summary)
        } catch {
            throw Failure(text: error.localizedDescription)
        }
    }

    private struct Failure: Error, CustomLocalizedStringResourceConvertible {
        var text: String
        var localizedStringResource: LocalizedStringResource { "\(text)" }
    }
}
#endif
