import SwiftUI

struct ContentView: View {
    @ObservedObject var session: SessionManager
    @ObservedObject var settings: AppSettings

    /// Ancho a partir del cual se usan dos columnas (iPhone Duo abierto).
    private static let wideLayoutMinWidth: CGFloat = 700

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width >= Self.wideLayoutMinWidth {
                wideLayout
            } else {
                compactLayout
            }
        }
        .tint(DictaTheme.accent)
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

    // MARK: Diseños

    /// Pantalla angosta (iPhone normal o Duo cerrado): una sola lista.
    private var compactLayout: some View {
        NavigationStack {
            Form {
                sessionSection
                testSection
                historySection
                SettingsForm(settings: settings)
                timeoutSection
                keyboardSetupSection
            }
            .navigationTitle("Dicta")
        }
    }

    /// Pantalla ancha (Duo abierto): secciones a la izquierda y contenido a la derecha, como Ajustes del iPad.
    private var wideLayout: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(Pane.allCases, selection: $pane) { item in
                NavigationLink(value: item) {
                    Label {
                        Text(item.title)
                    } icon: {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(item.color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                }
            }
            .navigationTitle("Dicta")
            .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 360)
        } detail: {
            NavigationStack {
                Form { paneContent(pane ?? .session) }
                    .navigationTitle((pane ?? .session).title)
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    @ViewBuilder
    private func paneContent(_ pane: Pane) -> some View {
        switch pane {
        case .session:
            sessionSection
            testSection
            timeoutSection
        case .history:
            historySection
        case .settings:
            SettingsForm(settings: settings)
        case .keyboard:
            keyboardSetupSection
        }
    }

    enum Pane: String, CaseIterable, Identifiable {
        case session, history, settings, keyboard
        var id: String { rawValue }

        var title: String {
            switch self {
            case .session: "Sesión y prueba"
            case .history: "Recientes"
            case .settings: "Transcripción y limpieza"
            case .keyboard: "Activar el teclado"
            }
        }

        var systemImage: String {
            switch self {
            case .session: "mic.fill"
            case .history: "clock.arrow.circlepath"
            case .settings: "waveform"
            case .keyboard: "keyboard"
            }
        }

        var color: Color {
            switch self {
            case .session: DictaTheme.accent
            case .history: Color(red: 1, green: 149 / 255, blue: 0)
            case .settings: Color(red: 88 / 255, green: 86 / 255, blue: 214 / 255)
            case .keyboard: DictaTheme.inactive
            }
        }
    }

    @State private var pane: Pane? = .session
    @State private var justFinished = false
    @State private var autoRecordOnReturn = SharedState.autoRecordOnReturn
    @State private var history = SharedState.history
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmClearHistory = false
    @State private var copiedEntryID: UUID?
    @State private var showAllHistory = false
    private static let collapsedHistoryCount = 3

    // MARK: Sesión

    private var sessionSection: some View {
        Section {
            if session.isSessionActive {
                Label("Micrófono listo", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(DictaTheme.success)
                    .font(.headline)
                Text("Vuelve a tu app deslizando hacia la derecha sobre la barra de abajo y dicta con el teclado de Dicta.")
                Button("Terminar sesión", role: .destructive) { session.endSession() }
            } else {
                Text("Inicia una sesión para dictar desde el teclado en cualquier app. La sesión queda activa en segundo plano (verás el punto naranja del micrófono).")
                Button {
                    Haptics.tap()
                    Task { await session.startSession() }
                } label: {
                    Label("Iniciar sesión", systemImage: "mic.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: 12))
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 12, trailing: 16))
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
            VStack(spacing: 12) {
                MicPillButton(
                    phase: testPhase,
                    meter: session.meter,
                    diameter: 64,
                    recordingWidth: 220,
                    action: testMicTapped
                )
                .accessibilityLabel(recordLabel)
                Text(recordLabel)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .onChange(of: session.lastTranscript) { _, text in
                guard !text.isEmpty else { return }
                Haptics.textInserted()
                justFinished = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { justFinished = false }
            }

            if !session.lastTranscript.isEmpty {
                Text(session.lastTranscript)
                    .textSelection(.enabled)
                Button("Copiar") { UIPasteboard.general.string = session.lastTranscript }
            }
        } header: {
            Text("Probar aquí")
        }
    }

    // MARK: Historial

    private var historySection: some View {
        Section {
            if history.isEmpty {
                Text("Aquí aparecerán tus últimas transcripciones (desde el teclado o desde esta app).")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(showAllHistory ? history : Array(history.prefix(Self.collapsedHistoryCount))) { entry in
                    Button {
                        UIPasteboard.general.string = entry.text
                        copiedEntryID = entry.id
                    } label: {
                        HStack {
                            Text(entry.text)
                                .multilineTextAlignment(.leading)
                            if copiedEntryID == entry.id {
                                Spacer()
                                Image(systemName: "checkmark").foregroundStyle(.green)
                            }
                        }
                    }
                    .tint(.primary)
                }
                if history.count > Self.collapsedHistoryCount {
                    Button(showAllHistory ? "Ver menos" : "Ver todas (\(history.count))") {
                        withAnimation { showAllHistory.toggle() }
                    }
                }
                Button("Borrar historial", role: .destructive) { confirmClearHistory = true }
                    .confirmationDialog("¿Borrar todo el historial?", isPresented: $confirmClearHistory, titleVisibility: .visible) {
                        Button("Borrar historial", role: .destructive) {
                            SharedState.clearHistory()
                            history = []
                        }
                    }
            }
        } header: {
            Text("Recientes")
        } footer: {
            if !history.isEmpty { Text("Toca una transcripción para copiarla.") }
        }
        .onAppear { history = SharedState.history }
        .onChange(of: session.lastTranscript) { _, _ in history = SharedState.history }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { history = SharedState.history }
        }
    }

    private var testPhase: MicPillButton.Phase {
        switch session.status {
        case .idle: .unavailable
        case .recording: .recording
        case .processing: .processing
        case .listening: justFinished ? .done : .ready
        }
    }

    private func testMicTapped() {
        switch session.status {
        case .idle:
            Haptics.tap()
            Task { await session.startSession() }
        case .listening:
            Haptics.startRecording()
            session.toggleRecording()
        case .recording:
            Haptics.stopRecording()
            session.toggleRecording()
        case .processing:
            break
        }
    }

    private var recordLabel: String {
        switch session.status {
        case .idle: "Toca para iniciar la sesión"
        case .recording: "Escuchando… toca para terminar"
        case .processing: "Transcribiendo…"
        case .listening: "Toca para grabar"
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
