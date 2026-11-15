import SwiftUI

struct MacSettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var controller: MacDictationController

    var body: some View {
        Form {
            Section {
                Picker("Mantén presionada", selection: $settings.hotkey) {
                    ForEach(HotkeyChoice.allCases) { Text($0.label).tag($0) }
                }
                Text("Toca la tecla dos veces seguidas para grabar sin mantenerla; vuelve a presionarla para terminar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if settings.hotkey == .fn {
                    Text("Para usar Fn/🌐: Ajustes del Sistema › Teclado › «Al presionar la tecla 🌐» → «No hacer nada».")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Toggle("Abrir Dicta al iniciar la Mac", isOn: Binding(
                    get: { controller.launchAtLogin },
                    set: { controller.setLaunchAtLogin($0) }
                ))
            } header: {
                Text("General")
            }

            Section {
                LabeledContent("Accesibilidad") {
                    if controller.accessibilityGranted {
                        Text("Concedido ✓").foregroundStyle(.green)
                    } else {
                        Button("Conceder…") { controller.requestAccessibility() }
                    }
                }
                Text("Dicta lo necesita para detectar la tecla y pegar el texto. Si acabas de concederlo y el atajo no responde, cierra y vuelve a abrir Dicta.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Permisos")
            }

            SettingsForm(settings: settings)
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 620)
    }
}
