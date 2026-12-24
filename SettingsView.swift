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
    private let appVersion = "V21 (Manutenção Temporária)"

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

                    Button {
                        removeDuplicateRecordsByCode()
                    } label: {
                        Label("Remover duplicados (por código)", systemImage: "wand.and.stars")
                    }
                    .disabled(store.records.isEmpty)
                } header: {
                    Text("Cópia de segurança e Manutenção")
                } footer: {
                    Text("Ferramenta temporária: remove apenas registros com o mesmo Código (Cat#), mantendo a cópia com foto. Discos iguais com códigos diferentes são preservados.")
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
                    .disabled(store.records.isEmpty && store.consignees.isEmpty)
                } header: {
                    Text("Zona de perigo")
                } footer: {
                    Text("Apaga permanentemente todos os discos, fotos e consignados deste iPhone. Sua chave do Gemini é mantida. Exporte um backup antes de continuar.")
                }

                Section {
                    HStack {
                        Text("Desenvolvido por")
                        Spacer()
                        Text("MWInfo")
                            .fontWeight(.semibold)
                    }
                    HStack {
                        Text("Versão")
                        Spacer()
                        Text(appVersion)
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("Sobre")
                } footer: {
                    Text("© 2026 MWInfo. Todos os direitos reservados.")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 4)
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

    // MARK: - Remover duplicados (temporário — por código Cat#)

    private func removeDuplicateRecordsByCode() {
        var seenBestByCode: [String: VinylRecord] = [:]
        var recordsWithoutCode: [VinylRecord] = []
        var removedCount = 0

        for record in store.records {
            let code = record.catalogNumber
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .uppercased()

            if code.isEmpty {
                recordsWithoutCode.append(record)
                continue
            }

            if let existing = seenBestByCode[code] {
                let recordScore = (record.photos.count * 10) + (record.salePrice > 0 ? 2 : 0) + (record.dateSold != nil ? 1 : 0)
                let existingScore = (existing.photos.count * 10) + (existing.salePrice > 0 ? 2 : 0) + (existing.dateSold != nil ? 1 : 0)
                if recordScore > existingScore {
                    seenBestByCode[code] = record
                }
                removedCount += 1
            } else {
                seenBestByCode[code] = record
            }
        }

        if removedCount > 0 {
            // Preserva a ordem original mantendo apenas o vencedor de cada código
            let keptIds = Set(seenBestByCode.values.map { $0.id }).union(recordsWithoutCode.map { $0.id })
            store.records = store.records.filter { keptIds.contains($0.id) }
            alertMessage = "Limpeza concluída: \(removedCount) duplicado(s) com mesmo código removido(s). Total atual: \(store.records.count) disco(s)."
        } else {
            alertMessage = "Nenhum disco duplicado com o mesmo código (Cat#) foi encontrado."
        }
        showingAlert = true
    }

    // MARK: - Busca de capas em lote (iTunes + MusicBrainz)

    private func fetchMissingCoversInBatch() async {
        let targets = store.records.filter { $0.photos.isEmpty }
        guard !targets.isEmpty else { return }

        await MainActor.run {
            isFetchingCovers = true
            shouldCancelFetch = false
            fetchProgressCurrent = 0
            fetchProgressTotal = targets.count
            fetchFoundCount = 0
            fetchCurrentTitle = ""
        }

        var found = 0

        for (index, record) in targets.enumerated() {
            if shouldCancelFetch { break }

            await MainActor.run {
                fetchProgressCurrent = index + 1
                fetchCurrentTitle = "\(record.artist) - \(record.title)"
            }

            let cleanArtist = cleanForSearch(record.artist)
            let cleanTitle = cleanForSearch(record.title)
            guard !cleanArtist.isEmpty || !cleanTitle.isEmpty else { continue }

            var coverData: Data? = await fetchCoverFromiTunes(artist: cleanArtist, title: cleanTitle)
            if coverData == nil {
                coverData = await fetchCoverFromMusicBrainz(artist: cleanArtist, title: cleanTitle)
            }

            if let data = coverData {
                await MainActor.run {
                    if var current = store.records.first(where: { $0.id == record.id }) {
                        current.photos.append(RecordPhoto(tag: .cover, imageData: data))
                        store.update(current)
                    }
                    found += 1
                    fetchFoundCount = found
                }
            }

            // Pequena pausa para evitar bloqueio de requisições nas APIs públicas
            try? await Task.sleep(nanoseconds: 250_000_000)
        }

        await MainActor.run {
            let cancelled = shouldCancelFetch
            isFetchingCovers = false
            shouldCancelFetch = false
            fetchCurrentTitle = ""
            alertMessage = cancelled
                ? "Busca interrompida. \(found) capa(s) adicionada(s) até agora."
                : "Busca concluída! \(found) capa(s) encontrada(s) de \(targets.count) disco(s) sem foto."
            showingAlert = true
        }
    }

    private func normalizedMatchText(_ text: String) -> String {
        text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private func fetchCoverFromiTunes(artist: String, title: String) async -> Data? {
        let term = "\(artist) \(title)".trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty,
              let encoded = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://itunes.apple.com/search?term=\(encoded)&entity=album&limit=10") else {
            return nil
        }

        var req = URLRequest(url: url)
        req.timeoutInterval = 8

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let results = json["results"] as? [[String: Any]] else {
                return nil
            }

            let targetArtist = normalizedMatchText(artist)
            let targetTitle = normalizedMatchText(title)

            let matchedItem = results.first { item in
                let itemArtist = normalizedMatchText(item["artistName"] as? String ?? "")
                let itemTitle = normalizedMatchText(item["collectionName"] as? String ?? "")

                let artistMatches = targetArtist.isEmpty ||
                    itemArtist.contains(targetArtist) ||
                    targetArtist.contains(itemArtist)

                let titleMatches = targetTitle.isEmpty ||
                    itemTitle.contains(targetTitle) ||
                    targetTitle.contains(itemTitle)

                return artistMatches && titleMatches
            }

            if let item = matchedItem,
               let art100 = item["artworkUrl100"] as? String {
                let art600 = art100.replacingOccurrences(of: "100x100bb", with: "600x600bb")
                if let imgURL = URL(string: art600),
                   let (imgData, imgResp) = try? await URLSession.shared.data(from: imgURL),
                   let imgHttp = imgResp as? HTTPURLResponse, imgHttp.statusCode == 200,
                   let img = UIImage(data: imgData),
                   let compressed = img.compressedForCatalog() {
                    return compressed
                }
            }
        } catch {
            return nil
        }
        return nil
    }

    private func fetchCoverFromMusicBrainz(artist: String, title: String) async -> Data? {
        guard !artist.isEmpty, !title.isEmpty else { return nil }
        let queryRaw = "artist:\"\(artist)\" AND release:\"\(title)\""
        guard let encoded = queryRaw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let mbURL = URL(string: "https://musicbrainz.org/ws/2/release/?query=\(encoded)&fmt=json&limit=3") else {
            return nil
        }

        var mbReq = URLRequest(url: mbURL)
        mbReq.setValue("MidiaInteligente/21.0 (ios-app)", forHTTPHeaderField: "User-Agent")
        mbReq.timeoutInterval = 8

        do {
            let (data, response) = try await URLSession.shared.data(for: mbReq)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let releases = json["releases"] as? [[String: Any]] else {
                return nil
            }

            for release in releases {
                guard let mbid = release["id"] as? String,
                      let artURL = URL(string: "https://coverartarchive.org/release/\(mbid)/front-500") else { continue }
                var artReq = URLRequest(url: artURL)
                artReq.timeoutInterval = 6
                if let (imgData, imgResp) = try? await URLSession.shared.data(for: artReq),
                   let imgHttp = imgResp as? HTTPURLResponse, imgHttp.statusCode == 200,
                   let img = UIImage(data: imgData),
                   let compressed = img.compressedForCatalog() {
                    return compressed
                }
            }
        } catch {
            return nil
        }
        return nil
    }

    private func cleanForSearch(_ text: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(.whitespaces)
        let filteredScalars = text.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character(" ") }
        return String(filteredScalars)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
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

    // MARK: - Importação de Planilha CSV (com trava por Código Cat#)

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

                func getOrCreateConsignee(named name: String) -> UUID {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let existing = store.consignees.first(where: { $0.tradeName.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                        return existing.id
                    }
                    let newConsignee = Consignee(tradeName: trimmed)
                    store.addConsignee(newConsignee)
                    return newConsignee.id
                }

                var existingCodes = Set(
                    store.records
                        .map { $0.catalogNumber.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
                        .filter { !$0.isEmpty }
                )

                var importedRecords: [VinylRecord] = []
                var skippedCount = 0
                var availableCount = 0
                var consignedCount = 0
                var soldCount = 0

                let dateFormatter = DateFormatter()
                dateFormatter.locale = Locale(identifier: "pt_BR")
                dateFormatter.dateFormat = "dd/MM/yyyy"

                for row in rows.dropFirst() {
                    func col(_ index: Int) -> String {
                        guard index < row.count else { return "" }
                        return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
                    }

                    let code = col(0)
                    let artist = col(1)
                    let title = col(2)
                    if artist.isEmpty && title.isEmpty { continue }

                    let upperCode = code.uppercased()
                    if !upperCode.isEmpty && existingCodes.contains(upperCode) {
                        skippedCount += 1
                        continue
                    }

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
                    if !upperCode.isEmpty {
                        existingCodes.insert(upperCode)
                    }
                }

                store.records.insert(contentsOf: importedRecords, at: 0)

                alertMessage = "Planilha importada: \(importedRecords.count) novo(s) (\(availableCount) disponíveis, \(consignedCount) consignados com Flavio, \(soldCount) vendidos). Ignorados (já existiam): \(skippedCount)."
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
