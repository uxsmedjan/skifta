import SwiftUI
import ServiceManagement

final class SwitchSettings: ObservableObject {
    @Published var allowed = false
    @Published var blocked = false
    @Published var listening = false
    @Published var failed = false
    @Published var login = false
    @Published var showIcon = false
    var enable: (Bool) -> Void = { _ in }
    var setLogin: (Bool) -> Void = { _ in }
    var setIcon: (Bool) -> Void = { _ in }
    var grant: () -> Void = {}

    var message: String {
        if blocked { return tr("Quit AltTab Local first.", "Avsluta AltTab Local först.") }
        if !allowed { return tr("Accessibility access required", "Åtkomst till Hjälpmedel krävs") }
        if failed { return tr("Shortcut unavailable. Try again.", "Kortkommandot är inte tillgängligt. Försök igen.") }
        return listening ? tr("Switching between windows", "Växlar mellan fönster")
                         : tr("System switcher active", "Systemets växlare är aktiv")
    }
}

struct SettingsView: View {
    @ObservedObject var model: SwitchSettings

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 62, height: 62)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Fönsterskift").font(.title2.bold())
                    Text(tr("One row for every window.", "En rad för varje fönster."))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            VStack(alignment: .leading, spacing: 12) {
                Toggle(tr("Switch windows with ⌘Tab", "Växla fönster med ⌘Tab"),
                       isOn: Binding(get: { model.listening }, set: model.enable))
                    .toggleStyle(.switch).disabled(model.blocked || !model.allowed)
                Label(model.message, systemImage: model.listening ? "checkmark.circle.fill" : "info.circle")
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if !model.allowed {
                    Text(tr("Allow access so the app can list and focus your windows. It does not take screenshots.",
                            "Tillåt åtkomst för att lista och aktivera fönster. Appen tar inga skärmbilder."))
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button(tr("Open Accessibility…", "Öppna Hjälpmedel…"), action: model.grant)
                }
                Divider()
                Toggle(tr("Open at login", "Öppna vid inloggning"), isOn: Binding(get: { model.login }, set: model.setLogin))
                Toggle(tr("Always show menu bar icon", "Visa alltid ikonen i menyraden"),
                       isOn: Binding(get: { model.showIcon }, set: model.setIcon))
            }
            .padding(16).background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 13))
            Text(tr("Hold ⌘ and press Tab. Shift goes back. Release ⌘ to select or press Esc to cancel. Reopen the app to change settings.",
                    "Håll ned ⌘ och tryck på Tab. Skift går bakåt. Släpp ⌘ för att välja eller tryck Esc för att avbryta. Öppna appen igen för att ändra inställningarna."))
                .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Button(tr("About", "Om")) { NSApp.orderFrontStandardAboutPanel(nil) }
                Spacer()
                Button(tr("Quit", "Avsluta")) { NSApp.terminate(nil) }.keyboardShortcut("q")
                Button(tr("Done", "Klar")) { NSApp.keyWindow?.close() }.keyboardShortcut(.defaultAction)
            }
        }.padding(22).frame(width: 408).fixedSize(horizontal: false, vertical: true)
    }
}
