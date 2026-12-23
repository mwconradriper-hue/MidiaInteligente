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

    // Dupla confirmação para limpar a base de dados com segurança
    @State private var showingFirstClearWarning = false
    @State private var showingFinalClearSheet = false
    @State private var clearConfirmationText = ""

    // Mude aqui a cada nova versão compilada
    private let appVersion = "V18 (Prensagem Nacional)"

    var body: some View {
        NavigationStack {
            Form {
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
                    HStack {
                        Text("Versão")
                        Spacer()
                        Text(appVersion)
                            .foregroundColor(.secondary)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showingFirstClearWarning = true
                    } label: {
                        Label("Limpar base de dados", systemImage: "trash")
                    }
                    .disabled(store.records.isEmpty && store.consignees.isEmpty)
                } header: {
                    Text("Zona de perigo")
                } footer: {
                    Text("Apaga permanentemente todos os discos, fotos e consignados deste iPhone. Sua chave do Gemini é mantida. Exporte um backup antes de continuar.")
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
            .fileImporter(
                isPresented: $showingCSVImporter,
                allowedContentTypes: [.commaSeparatedText, .plainText],
                allowsMultipleSelection: false
            ) { result in
                handleCSVImport(result)
            }
            .alert("Aviso", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
            .alert("Limpar toda a base de dados?", isPresented: $showingFirstClearWarning) {
                Button("Cancelar", role: .cancel) {}
                Button("Continuar", role: .destructive) {
                    clearConfirmationText = ""
                    showingFinalClearSheet = true
                }
            } message: {
                Text("Você está prestes a apagar \(store.records.count) disco(s) e \(store.consignees.count) consignado(s). Recomendamos exportar um backup (.json) antes.")
            }
            .sheet(isPresented: $showingFinalClearSheet) {
                NavigationStack {
                    Form {
                        Section {
                            Text("Para confirmar a exclusão permanente de \(store.records.count) disco(s) e \(store.consignees.count) consignado(s), digite a palavra APAGAR abaixo.")
                                .font(.subheadline)
                            TextField("Digite APAGAR", text: $clearConfirmationText)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                        } header: {
                            Text("Confirmação final")
                        } footer: {
                            Text("Esta ação não pode ser desfeita. Sua chave da API do Gemini não será removida.")
                        }

                        Section {
                            Button(role: .destructive) {
                                clearAllData()
                            } label: {
                                HStack {
                                    Spacer()
                                    Text("Apagar tudo definitivamente")
                                        .font(.headline)
                                    Spacer()
                                }
                            }
                            .disabled(clearConfirmationText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() != "APAGAR")
                        }
                    }
                    .navigationTitle("Confirmar limpeza")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancelar") {
                                showingFinalClearSheet = false
                                clearConfirmationText = ""
                            }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func clearAllData() {
        let removedRecords = store.records.count
        let removedConsignees = store.consignees.count
        store.records = []
        store.consignees = []
        showingFinalClearSheet = false
        clearConfirmationText = ""
        alertMessage = "Base limpa com sucesso: \(removedRecords) disco(s) e \(removedConsignees) consignado(s) removidos."
        showingAlert = true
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

    // MARK: - Importação de Planilha CSV

    private func handleCSVImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
            }

            do {
                let data = try Data(contentsOf: url)
                let content = String(data: data, encoding: .utf8)
                    ?? String(data: data, encoding: .isoLatin1)
                    ?? String(data: data, encoding: .windowsCP1252)

                guard let csvText = content, !csvText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    alertMessage = "O arquivo CSV está vazio ou não pôde ser lido."
                    showingAlert = true
                    return
                }

                let rows = parseCSV(csvText)
                guard rows.count > 1 else {
                    alertMessage = "A planilha não possui linhas de dados para importar."
                    showingAlert = true
                    return
                }

                // Garante que o parceiro Flavio exista
                func getOrCreateConsignee(named name: String) -> UUID {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let existing = store.consignees.first(where: { $0.tradeName.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                        return existing.id
                    }
                    let newConsignee = Consignee(tradeName: trimmed)
                    store.addConsignee(newConsignee)
                    return newConsignee.id
                }

                var importedRecords: [VinylRecord] = []
                var availableCount = 0
                var consignedCount = 0
                var soldCount = 0

                let dateFormatter = DateFormatter()
                dateFormatter.locale = Locale(identifier: "pt_BR")
                dateFormatter.dateFormat = "dd/MM/yyyy"

                // Pula o cabeçalho (índice 0)
                for row in rows.dropFirst() {
                    func col(_ index: Int) -> String {
                        guard index < row.count else { return "" }
                        return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
                    }

                    // Ordem da planilha:
                    // 0:Código, 1:Artista, 2:Título, 3:Local, 4:Situação, 5:Passado ao Flavio,
                    // 6:Data da venda, 7:Valor total, 8:Repasse (sua parte), 9:Data do repasse,
                    // 10:Formato, 11:Ano, 12:Estado, 13:Preço anunciado
                    let code = col(0)
                    let artist = col(1)
                    let title = col(2)
                    if artist.isEmpty && title.isEmpty { continue }

                    let local = col(3)
                    let situacao = col(4)
                    let dataVendaStr = col(6)
                    let valorTotal = parseBRL(col(7))
                    let repasse = parseBRL(col(8))
                    let dataRepasseStr = col(9)
                    let formatoStr = col(10)
                    let ano = col(11)
                    let estadoStr = col(12)
                    let precoAnunciado = parseBRL(col(13))

                    let isSold = situacao.localizedCaseInsensitiveContains("repassado") || situacao.localizedCaseInsensitiveContains("vendido")
                    let isFlavio = local.localizedCaseInsensitiveContains("flavio") || isSold

                    var status: RecordStatus = .available
                    var consignedToId: UUID? = nil

                    if isSold {
                        status = .sold
                        consignedToId = getOrCreateConsignee(named: "Flavio")
                        soldCount += 1
                    } else if isFlavio {
                        status = .consigned
                        consignedToId = getOrCreateConsignee(named: "Flavio")
                        consignedCount += 1
                    } else {
                        status = .available
                        availableCount += 1
                    }

                    let format = detectFormat(from: formatoStr)
                    let finalSalePrice = valorTotal > 0 ? valorTotal : precoAnunciado
                    let dateSold = !dataVendaStr.isEmpty ? dateFormatter.date(from: dataVendaStr) : nil

                    var noteParts: [String] = []
                    if !estadoStr.isEmpty {
                        noteParts.append("Estado: \(estadoStr)")
                    }
                    if !formatoStr.isEmpty {
                        noteParts.append("Detalhe do formato: \(formatoStr)")
                    }
                    if precoAnunciado > 0 && valorTotal > 0 && precoAnunciado != valorTotal {
                        noteParts.append("Preço anunciado: R$ \(String(format: "%.2f", precoAnunciado))")
                    }
                    if !dataRepasseStr.isEmpty {
                        noteParts.append("Data do repasse: \(dataRepasseStr)")
                    }

                    let record = VinylRecord(
                        title: title,
                        artist: artist,
                        year: ano,
                        format: format,
                        catalogNumber: code,
                        status: status,
                        salePrice: finalSalePrice,
                        amountReceived: repasse,
                        consignedToId: consignedToId,
                        notes: noteParts.joined(separator: "\n"),
                        dateSold: dateSold
                    )
                    importedRecords.append(record)
                }

                // Mantém a ordem LP001 -> LP235 no topo da lista
                store.records.insert(contentsOf: importedRecords, at: 0)

                alertMessage = "Planilha importada: \(importedRecords.count) disco(s) (\(availableCount) disponíveis, \(consignedCount) consignados com Flavio, \(soldCount) vendidos)."
                showingAlert = true

            } catch {
                alertMessage = "Erro ao ler o arquivo CSV: \(error.localizedDescription)"
                showingAlert = true
            }

        case .failure(let error):
            alertMessage = "Falha ao selecionar planilha: \(error.localizedDescription)"
            showingAlert = true
        }
    }

    private func parseBRL(_ text: String) -> Double {
        let cleaned = text
            .replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(cleaned) ?? 0.0
    }

    private func detectFormat(from text: String) -> MediaFormat {
        let lower = text.lowercased()
        if lower.contains("cd") { return .cd }
        if lower.contains("k7") || lower.contains("cassete") { return .k7 }
        if lower.contains("dvd") || lower.contains("blu-ray") { return .dvd }
        return .lp
    }

    /// Parser RFC-4180 que suporta vírgulas/ponto-e-vírgula, aspas e quebras de linha dentro de células
    private func parseCSV(_ input: String) -> [[String]] {
        let cleanedInput = input.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let firstLine = cleanedInput.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? ""
        let delimiter: Character = firstLine.filter({ $0 == ";" }).count > firstLine.filter({ $0 == "," }).count ? ";" : ","

        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var insideQuotes = false

        var index = cleanedInput.startIndex
        while index < cleanedInput.endIndex {
            let char = cleanedInput[index]

            if char == "\"" {
                let nextIndex = cleanedInput.index(after: index)
                if insideQuotes && nextIndex < cleanedInput.endIndex && cleanedInput[nextIndex] == "\"" {
                    currentField.append("\"")
                    index = cleanedInput.index(after: nextIndex)
                    continue
                } else {
                    insideQuotes.toggle()
                }
            } else if char == delimiter && !insideQuotes {
                currentRow.append(currentField)
                currentField = ""
            } else if char == "\n" && !insideQuotes {
                currentRow.append(currentField)
                if currentRow.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                    rows.append(currentRow)
                }
                currentRow = []
                currentField = ""
            } else {
                currentField.append(char)
            }

            index = cleanedInput.index(after: index)
        }

        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField)
            if currentRow.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                rows.append(currentRow)
            }
        }

        return rows
    }
}
