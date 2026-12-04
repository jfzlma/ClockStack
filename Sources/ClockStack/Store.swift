import Foundation
import ServiceManagement
import ClockStackCore

final class Store: ObservableObject {
    private static let key = "preferences"

    @Published var prefs: Preferences {
        didSet {
            guard prefs != oldValue else { return }
            save()
            onChange?()
        }
    }
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var loginError: String?
    @Published var hiddenByMacOS = false

    var onChange: (() -> Void)?
    let isFirstLaunch: Bool

    init() {
        // Carry settings over from the app's earlier name.
        if UserDefaults.standard.data(forKey: Self.key) == nil,
           let old = UserDefaults(suiteName: "local.zonebar.app")?.data(forKey: Self.key) {
            UserDefaults.standard.set(old, forKey: Self.key)
        }
        let data = UserDefaults.standard.data(forKey: Self.key)
        isFirstLaunch = data == nil
        prefs = data.flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? .initial
        if isFirstLaunch { save() }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(prefs) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    func add(_ option: ZoneOption) {
        prefs.clocks.append(Clock(zoneID: option.zoneID,
                                  label: option.zoneID == Clock.localZoneID ? "Local" : option.city))
    }

    func remove(_ clock: Clock) { prefs.clocks.removeAll { $0.id == clock.id } }

    func move(_ clock: Clock, by step: Int) {
        guard let i = prefs.clocks.firstIndex(where: { $0.id == clock.id }),
              prefs.clocks.indices.contains(i + step) else { return }
        prefs.clocks.swapAt(i, i + step)
    }

    func setLaunchAtLogin(_ on: Bool) {
        loginError = nil
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            loginError = error.localizedDescription
        }
        refreshLoginStatus()
        if on, SMAppService.mainApp.status == .requiresApproval {
            loginError = "Allow ClockStack in System Settings › General › Login Items."
        }
    }

    func refreshLoginStatus() { launchAtLogin = SMAppService.mainApp.status == .enabled }
}
