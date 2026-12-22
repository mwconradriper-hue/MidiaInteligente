import SwiftUI
import UniformTypeIdentifiers

struct JSONBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: RecordStore

    @State private var showingExporter = false
    @State private var showingImporter = false
    @State private var exportDocument: JSONBackupDocument?
    @State private var alertMessage = ""
    @State private var showingAlert = false

    // Mude aqui a cada nova versão compilada
    private let appVersion = "V9 (Gemini + Câmera + Artes)"

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Modo de utilização", selection: $store.appMode) {
                        ForEach(AppMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Modo de utilização")
                } footer: {
                    Text(
                        store.appMode == .collector
                        ? "Focado em catalogar a coleção, capas e estado de conservação."
                        : "Ativa campos de custo, preço de venda, valor recebido e controle financeiro."
                    )
                }

                Section {
                    SecureField("Cole sua chave do Google AI Studio (AIza...)", text: $store.geminiAPIKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Inteligência Artificial (Gemini)")
                } footer: {
                    Text("Usada para identificar discos pela foto da capa ou pelo nome. Crie sua chave gratuita em aistudio.google.com.")
                }

                Section("Consignados e parceiros") {
                    NavigationLink(destination: ConsigneesView()) {
                        Label("Gerenciar consignados (\(store.consignees.count))", systemImage: "storefront")
                    }
                }

                Section {
                    Button {
                        prepareBackup()
                    } label: {
                        Label("Exportar cópia de segurança (.json)", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        showingImporter = true
                    } label: {
                        Label("Restaurar cópia de segurança (.json)", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Cópia de segurança (Local / iCloud / Drive)")
                } footer: {
                    Text("Os dados ficam guardados no iPhone. Use a exportação para guardar uma cópia no iCloud Drive ou no Google Drive.")
                }

                Section("Resumo do catálogo") {
                    HStack {
                        Text("Total de discos")
                        Spacer()
                        Text("\(store.records.count)")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Consignados cadastrados")
                        Spacer()
                        Text("\(store.consignees.count)")
                            .foregroundColor(.secondary)
                    }
                    if store.appMode == .seller {
                        HStack {
                            Text("Total vendido")
                            Spacer()
                            Text(store.totalSalesRevenue, format: .currency(code: "BRL"))
                                .foregroundColor(.secondary)
                        }
                        HStack {
                            Text("Total recebido")
                            Spacer()
                            Text(store.totalReceived, format: .currency(code: "BRL"))
                                .foregroundColor(.green)
                        }
                    }
                    HStack {
                        Text("Versão")
                        Spacer()
                        Text(appVersion)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Ajustes")
            .fileExporter(
                isPresented: $showingExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "MidiaInteligente_Backup"
            ) { result in
                switch result {
                case .success:
                    alertMessage = "Cópia de segurança exportada com sucesso."
                case .failure(let error):
                    alertMessage = "Erro ao exportar: \(error.localizedDescription)"
                }
                showingAlert = true
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .alert("Aviso", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    private func prepareBackup() {
        struct FullBackup: Codable {
            let records: [VinylRecord]
            let consignees: [Consignee]
        }

        let backup = FullBackup(records: store.records, consignees: store.consignees)
        if let encoded = try? JSONEncoder().encode(backup) {
            exportDocument = JSONBackupDocument(data: encoded)
            showingExporter = true
        } else {
            alertMessage = "Não foi possível gerar o arquivo de backup."
            showingAlert = true
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
            }

            do {
                let data = try Data(contentsOf: url)
                struct FullBackup: Codable {
                    let records: [VinylRecord]
                    let consignees: [Consignee]
                }

                if let full = try? JSONDecoder().decode(FullBackup.self, from: data) {
                    store.records = full.records
                    store.consignees = full.consignees
                    alertMessage = "Backup restaurado: \(full.records.count) discos e \(full.consignees.count) consignados."
                } else {
                    let legacyRecords = try JSONDecoder().decode([VinylRecord].self, from: data)
                    store.records = legacyRecords
                    alertMessage = "Backup antigo restaurado: \(legacyRecords.count) discos."
                }
            } catch {
                alertMessage = "Erro ao ler o arquivo JSON: \(error.localizedDescription)"
            }
            showingAlert = true

        case .failure(let error):
            alertMessage = "Falha ao selecionar arquivo: \(error.localizedDescription)"
            showingAlert = true
        }
    }
}
