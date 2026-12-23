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
    @State private var showingCSVImporter = false
    @State private var exportDocument: JSONBackupDocument?
    @State private var alertMessage = ""
    @State private var showingAlert = false

    // Busca de capas em lote
    @State private var isFetchingCovers = false
    @State private var shouldCancelFetch = false
    @State private var fetchProgressCurrent = 0
    @State private var fetchProgressTotal = 0
    @State private var fetchFoundCount = 0
    @State private var fetchCurrentTitle = ""

    // Dupla confirmação para limpar a base de dados com segurança
    @State private var showingFirstClearWarning = false
    @State private var showingFinalClearSheet = false
    @State private var clearConfirmationText = ""

    // Mude aqui a cada nova versão compilada
    private let appVersion = "V20 (Capas Precisas + Excluir Foto)"

    private var recordsWithoutCoverCount: Int {
        store.records.filter { $0.photos.isEmpty }.count
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if isFetchingCovers {
                        VStack(alignment: .leading, spacing: 8) {
                            ProgressView(value: Double(fetchProgressCurrent), total: max(1, Double(fetchProgressTotal)))
                            Text("Buscando \(fetchProgressCurrent) de \(fetchProgressTotal): \(fetchCurrentTitle)")
                                .font(.caption)
                                .lineLimit(1)
                            Text("Capas encontradas: \(fetchFoundCount)")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.green)
                            Button(role: .destructive) {
                                shouldCancelFetch = true
                            } label: {
                                Text("Parar busca")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .padding(.top, 2)
                        }
                        .padding(.vertical, 4)
                    } else {
                        Button {
                            Task { await fetchMissingCoversInBatch() }
                        } label: {
                            Label(
                                "Buscar capas em lote (\(recordsWithoutCoverCount) sem foto)",
                                systemImage: "photo.stack"
                            )
                        }
                        .disabled(recordsWithoutCoverCount == 0)
                    }
                } header: {
                    Text("Capas automáticas")
                } footer: {
                    Text("Consulta o iTunes e o MusicBrainz automaticamente para os discos sem foto. Não consome sua chave do Gemini.")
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

                    Button {
                        showingCSVImporter = true
                    } label: {
                        Label("Importar planilha (.csv)", systemImage: "tablecells")
                    }
                } header: {
                    Text("Cópia de segurança e Planilha")
                } footer: {
                    Text("Importe sua planilha .csv direto do Google Drive ou iCloud Drive. O app cria o parceiro Flavio e vincula os discos consignados e vendidos automaticamente.")
                }

                Section("Resumo do catálogo") {
                    HStack {
                        Text("Total de discos")
                        Spacer()
                        Text("\(store.records.count)")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Discos sem foto")
                        Spacer()
                        Text("\(recordsWithoutCoverCount)")
                            .foregroundColor(recordsWithoutCoverCount > 0 ? .orange : .secondary)
                    }
                    HStack {
                        Text("Consignados cadastrados")
                        Spacer()
                        Text("\(store.consignees.count)")
                            .foregroundColor(.secondary)
                    }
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

                Section {
                    Button(role: .destructive) {
                        showingFirstClearWarning = true
                    } label: {
                        Label("Limpar base de dados", systemImage: "trash")
                    }
                    .disabled(
