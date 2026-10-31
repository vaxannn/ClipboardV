import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage(Preferences.maxItemsKey) private var maxItems = 100
    @AppStorage(Preferences.retentionKey) private var retentionDays = Retention.twoDays.rawValue
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var count: Int
    @State private var confirmClear = false

    let store: ClipboardStore

    init(store: ClipboardStore) {
        self.store = store
        _count = State(initialValue: store.items.count)
    }

    var body: some View {
        Form {
            Section("Պատմություն") {
                LabeledContent("Պահել առավելագույնը") {
                    HStack(spacing: 6) {
                        TextField("", value: $maxItems, format: .number)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 60)
                        Stepper("", value: $maxItems, in: Preferences.maxItemsRange, step: 10)
                            .labelsHidden()
                        Text("հատ").foregroundStyle(.secondary)
                    }
                }
                Picker("Պահել վերջին", selection: $retentionDays) {
                    ForEach(Retention.allCases) { Text($0.title).tag($0.rawValue) }
                }
                LabeledContent("Հիմա պահված է", value: "\(count) հատ")
            }

            Section {
                Toggle("Բացել համակարգչի միացման ժամանակ", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do {
                            on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister()
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }

            Section {
                HStack {
                    Text("Պատմությունը պահվում է միայն այս Mac-ում։ Գաղտնաբառերի մենեջերներից պատճենվածը չի պահվում։")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Մաքրել պատմությունը", role: .destructive) { confirmClear = true }
                        .disabled(count == 0)
                }
            }
        }
        .formStyle(.grouped)
        .alert("Մաքրե՞լ ամբողջ պատմությունը", isPresented: $confirmClear) {
            Button("Մաքրել", role: .destructive) {
                store.clear()
                count = 0
            }
            Button("Չեղարկել", role: .cancel) {}
        } message: {
            Text("Բոլոր \(count) պատճենները կջնջվեն։ Այս գործողությունը հետ բերել հնարավոր չէ։")
        }
        .frame(width: 460)
        .fixedSize()
        .onChange(of: maxItems) { _, v in
            let clamped = min(max(v, Preferences.maxItemsRange.lowerBound), Preferences.maxItemsRange.upperBound)
            if clamped != v { maxItems = clamped }
            apply()
        }
        .onChange(of: retentionDays) { _, _ in apply() }
    }

    private func apply() {
        store.prune()
        count = store.items.count
    }
}
