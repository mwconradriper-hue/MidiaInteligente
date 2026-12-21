import SwiftUI
import UniformTypeIdentifiers

struct JSONBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: RecordStore
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var backupMessage = ""
    @State private var showBackupAlert = false

    private var exportDocument: JSONBackupDocument {
        let data = (try? JSONEncoder().encode(store.records)) ?? Data()
        return JSONBackupDocument(data: data)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Modo de utilização") {
                    Picker("Perfil", selection: $store.appMode) {
                        ForEach(AppMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(store.appMode == .collector
                         ? "Focado em catalogar a coleção, capas e estado de conservação."
                         : "Ativa a aba Vendas com preço de custo, venda, comprador e lucro.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("Cópia de segurança (Local / iCloud / Drive)") {
                    Button {
                        isExporting = true
                    } label: {
                        Label("Exportar cópia de segurança (.json)", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        isImporting = true
                    } label: {
                        Label("Restaurar cópia de segurança (.json)", systemImage: "square.and.arrow.down")
                    }

                    Text("Os dados ficam guardados no iPhone. Use a exportação para guardar uma cópia no iCloud Drive ou no Google Drive.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("Resumo do catálogo") {
                    LabeledContent("Total de discos", value: "\(store.records.count)")
                }
            }
            .navigationTitle("Ajustes")
            .fileExporter(
                isPresented: $isExporting,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "MidiaInteligente_Backup"
            ) { result in
                switch result {
                case .success:
                    backupMessage = "Cópia de segurança exportada com sucesso."
                case .failure(let error):
                    backupMessage = "Erro ao exportar: \(error.localizedDescription)"
                }
                showBackupAlert = true
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.json]
            ) { result in
                switch result {
                case .success(let url):
                    guard url.startAccessingSecurityScopedResource() else { return }
                    defer { url.stopAccessingSecurityScopedResource() }
                    if let data = try? Data(contentsOf: url),
                       let decoded = try? JSONDecoder().decode([VinylRecord].self, from: data) {
                        store.records = decoded
                        backupMessage = "Restaurados \(decoded.count) discos com sucesso."
                    } else {
                        backupMessage = "O ficheiro selecionado não é uma cópia de segurança válida."
                    }
                case .failure(let error):
                    backupMessage = "Erro ao importar: \(error.localizedDescription)"
                }
                showBackupAlert = true
            }
            .alert("Cópia de segurança", isPresented: $showBackupAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(backupMessage)
            }
        }
    }
}
