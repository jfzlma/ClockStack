import SwiftUI
import ClockStackCore

struct SettingsView: View {
    @ObservedObject var store: Store
    @State private var picking = false

    private var shownCount: Int { store.prefs.clocks.filter(\.showInBar).count }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Clocks").font(.headline)
                    Text("\(shownCount) of \(store.prefs.clocks.count) shown in the menu bar. Drag to reorder.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Button { picking = true } label: { Label("Add Clock", systemImage: "plus") }
                    .popover(isPresented: $picking, arrowEdge: .bottom) {
                        ZonePicker { store.add($0); picking = false }
                    }
            }

            if store.hiddenByMacOS {
                Label("There is no room for the clocks, so macOS is hiding them. Try the stacked layout, "
                      + "turn off names, or show fewer clocks.", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            List {
                ForEach($store.prefs.clocks) { $clock in
                    ClockRow(clock: $clock, store: store)
                }
                .onMove { store.prefs.clocks.move(fromOffsets: $0, toOffset: $1) }
            }
            .listStyle(.bordered)
            .alternatingRowBackgrounds14()
            .overlay {
                if store.prefs.clocks.isEmpty {
                    Text("No clocks yet. Choose Add Clock to pick a time zone.")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 180)

            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 8) {
                GridRow {
                    Toggle("24-hour time", isOn: $store.prefs.use24Hour)
                    Toggle("Show names", isOn: $store.prefs.showLabels)
                }
                GridRow {
                    Toggle("Show seconds", isOn: $store.prefs.showSeconds)
                    Toggle("Mark different day (+1 / −1)", isOn: $store.prefs.showDayShift)
                }
                GridRow {
                    Toggle("Stacked layout (narrower)", isOn: $store.prefs.stacked)
                    Toggle("Open at login", isOn: Binding(
                        get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) }))
                }
            }
            if let error = store.loginError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(20)
        .frame(minWidth: 500, minHeight: 400)
    }
}

private extension View {
    @ViewBuilder func alternatingRowBackgrounds14() -> some View {
        if #available(macOS 14, *) { alternatingRowBackgrounds(.disabled) } else { self }
    }
}

private struct ClockRow: View {
    @Binding var clock: Clock
    let store: Store

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
            Toggle("Show in menu bar", isOn: $clock.showInBar).labelsHidden()
                .help("Show in menu bar")
            VStack(alignment: .leading, spacing: 1) {
                TextField("Name", text: $clock.label).textFieldStyle(.plain)
                Text(clock.zoneID == Clock.localZoneID ? "Follows this Mac" : clock.zoneID.replacingOccurrences(of: "_", with: " "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(alignment: .trailing, spacing: 1) {
                    Text(ClockFormat.time(context.date, zone: clock.timeZone, prefs: store.prefs))
                        .monospacedDigit()
                    Text(ClockFormat.offset(context.date, zone: clock.timeZone))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Button { store.remove(clock) } label: { Image(systemName: "minus.circle") }
                .buttonStyle(.borderless)
                .help("Remove \(clock.label)")
                .accessibilityLabel("Remove \(clock.label)")
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Move Up") { store.move(clock, by: -1) }
            Button("Move Down") { store.move(clock, by: 1) }
            Divider()
            Button("Remove") { store.remove(clock) }
        }
    }
}

private struct ZonePicker: View {
    let choose: (ZoneOption) -> Void
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        let results = ZoneCatalog.search(query)
        VStack(spacing: 8) {
            TextField("Search city, zone or abbreviation", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit { if let first = results.first, !query.isEmpty { choose(first) } }
            List(results) { option in
                Button { choose(option) } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(option.city)
                        Text(option.detail).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .overlay {
                if results.isEmpty { Text("No time zone matches “\(query)”").foregroundStyle(.secondary) }
            }
        }
        .padding(12)
        .frame(width: 320, height: 360)
        .onAppear { focused = true }
    }
}
