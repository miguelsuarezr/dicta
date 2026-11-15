import SwiftUI

struct ContentView: View {
    @ObservedObject var session: SessionManager
    @ObservedObject var settings: AppSettings

    var body: some View {
        NavigationStack {
            Form {
                sessionSection
                testSection
                SettingsForm(settings: settings)
                timeoutSection
                keyboardSetupSection
            }
            .navigationTitle("Dicta")
        }
        .overlay {
            if session.openedFromKeyboard {
                ReturnHintView(
                    isReady: session.isSessionActive,
                    autoRecord: autoRecordOnReturn,
                    onDismiss: { session.openedFromKeyboard = false }
                )
                .transition(.opacity)
            }
        }
        .animation(.default, value: session.openedFromKeyboard)
    }

    @State private var autoRecordOnReturn = SharedState.autoRecordOnReturn

    // MARK: Sesión

    private var sessionSection: some View {
        Section {
            if session.isSessionActive {
                Label("Micrófono listo", systemImage: "mic.fill")
                    .foregroundStyle(.green)
                    .font(.headline)
                Text("Vuelve a tu app deslizando hacia la derecha sobre la barra de abajo y dicta con el teclado de Dicta.")
                Button("Terminar sesión", role: .destructive) { session.endSession() }
            } else {
                Text("Inicia una sesión para dictar desde el teclado en cualquier app. La sesión queda activa en segundo plano (verás el punto naranja del micrófono).")
                Button {
                    Task { await session.startSession() }
                } label: {
                    Label("Iniciar sesión", systemImage: "mic")
                }
            }
            if let error = session.lastError {
                Text(error).foregroundStyle(.red).font(.callout)
            }
        } header: {
            Text("Sesión")
        }
    }

    // MARK: Prueba dentro de la app

    private var testSection: some View {
        Section {
            Button {
                session.toggleRecording()
            } label: {
                HStack {
                    Image(systemName: recordIcon)
                    Text(recordLabel)
                    if session.status == .processing { Spacer(); ProgressView() }
                }
            }
            .disabled(!session.isSessionActive || session.status == .processing)

            if !session.lastTranscript.isEmpty {
                Text(session.lastTranscript)
                    .textSelection(.enabled)
                Button("Copiar") { UIPasteboard.general.string = session.lastTranscript }
            }
        } header: {
            Text("Probar aquí")
        } footer: {
            if !session.isSessionActive { Text("Inicia una sesión para probar.") }
        }
    }

    private var recordIcon: String {
        session.status == .recording ? "stop.circle.fill" : "record.circle"
    }

    private var recordLabel: String {
        switch session.status {
        case .recording: "Detener y transcribir"
        case .processing: "Transcribiendo…"
        default: "Grabar"
        }
    }

    private var timeoutSection: some View {
        Section {
            Toggle("Grabar al volver a tu app", isOn: $autoRecordOnReturn)
                .onChange(of: autoRecordOnReturn) { _, newValue in
                    SharedState.autoRecordOnReturn = newValue
                }
            Stepper("Cerrar tras \(session.timeoutMinutes) min sin dictar",
                    value: $session.timeoutMinutes, in: 1...60)
        } header: {
            Text("Sesión")
        } footer: {
            Text("Si «Grabar al volver» está activo, cuando el teclado abre Dicta para iniciar la sesión, al regresar a tu app empieza a grabar sin tocar nada.")
        }
    }

    // MARK: Instrucciones del teclado

    private var keyboardSetupSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("1. Ajustes › General › Teclado › Teclados › Agregar teclado › **Dicta**")
                Text("2. Toca **Dicta** y activa **Permitir acceso total** (lo necesita para recibir el texto de esta app; el teclado no envía nada a internet).")
                Text("3. En cualquier app, cambia al teclado Dicta con el botón 🌐.")
            }
            .font(.callout)
            Button("Abrir Ajustes") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        } header: {
            Text("Activar el teclado")
        }
    }
}
