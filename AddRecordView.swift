import SwiftUI
import PhotosUI
import Vision

struct MBSearchResult: Identifiable {
    let id: String
    let title: String
    let artist: String
    let year: String
    let country: String
    let label: String
    let catalogNumber: String
    let barcode: String
}

struct AddRecordView: View {
    @EnvironmentObject var store: RecordStore

    @State private var title = ""
    @State private var artist = ""
    @State private var year = ""
    @State private var label = ""
    @State private var genre = ""
    @State private var format: MediaFormat = .lp
    @State private var catalogNumber = ""
    @State private var barcode = ""
    @State private var country = ""
    @State private var edition = ""
    @State private var tracklist = ""
    @State private var coverCondition: RecordCondition = .veryGoodPlus
    @State private var mediaCondition: RecordCondition = .veryGoodPlus
    @State private var status: RecordStatus = .available
    @State private var costPrice = ""
    @State private var salePrice = ""
    @State private var buyerName = ""
    @State private var notes = ""

    @State private var photos: [RecordPhoto] = []
    @State private var selectedTag: PhotoTag = .cover
    @State private var pickerItem: PhotosPickerItem?

    @State private var isReadingOCR = false
    @State private var ocrMessage = ""
    @State private var showingSavedAlert = false

    // Busca gratuita MusicBrainz
    @State private var mbQuery = ""
    @State private var isSearchingMB = false
    @State private var mbMessage = ""
    @State private var mbResults: [MBSearchResult] = []
    @State private var showingMBResults = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Buscar dados online (MusicBrainz gratuito)") {
                    TextField("Artista, álbum, cat# ou código de barras", text: $mbQuery)
                        .autocorrectionDisabled()
                    Button {
                        Task { await searchMusicBrainz() }
                    } label: {
                        HStack {
                            if isSearchingMB {
                                ProgressView()
                                    .padding(.trailing, 4)
                            } else {
                                Image(systemName: "magnifyingglass")
                            }
                            Text(isSearchingMB ? "Buscando..." : "Buscar no MusicBrainz")
                                .font(.headline)
                        }
                    }
                    .disabled(isSearchingMB || (mbQuery.trimmingCharacters(in: .whitespaces).isEmpty && barcode.isEmpty && catalogNumber.isEmpty && title.isEmpty && artist.isEmpty))

                    if !mbMessage.isEmpty {
                        Text(mbMessage)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Fotos e leitura automática (progressiva)") {
                    Picker("Tipo da próxima foto", selection: $selectedTag) {
                        ForEach(PhotoTag.allCases) { tag in
                            Text(tag.rawValue).tag(tag)
                        }
                    }

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Adicionar foto (\(selectedTag.rawValue))", systemImage: "plus.circle.fill")
                            .font(.headline)
                    }

                    if !photos.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(photos) { photo in
                                    VStack(spacing: 4) {
                                        ZStack(alignment: .topTrailing) {
                                            if let uiImage = UIImage(data: photo.imageData) {
                                                Image(uiImage: uiImage)
                                                    .resizable()
                                                    .scaledToFill()
                                                    .frame(width: 96, height: 96)
                                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                            }
                                            Button {
                                                photos.removeAll { $0.id == photo.id }
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.title3)
                                                    .foregroundStyle(.white, .black.opacity(0.65))
                                            }
                                            .offset(x: 6, y: -6)
                                        }
                                        Text(photo.tag.rawValue)
                                            .font(.caption2.weight(.medium))
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.top, 6)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    if isReadingOCR {
                        ProgressView("Analisando imagem...")
                            .font(.caption)
                    } else if !ocrMessage.isEmpty {
                        Text(ocrMessage)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Identificação") {
                    TextField("Artista / Banda", text: $artist)
                    TextField("Título do álbum", text: $title)
                    Button {
                        let temp = artist
                        artist = title
                        title = temp
                    } label: {
                        Label("Inverter Artista / Título", systemImage: "arrow.up.arrow.down")
                            .font(.subheadline)
                    }

                    Picker("Formato", selection: $format) {
                        ForEach(MediaFormat.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    TextField("Ano", text: $year)
                        .keyboardType(.numberPad)
                    TextField("Género", text: $genre)
                }

                Section("Prensagem e catálogo") {
                    TextField("Selo / Gravadora", text: $label)
                    TextField("Nº de catálogo (ex: 320.7003)", text: $catalogNumber)
                    TextField("Código de barras", text: $barcode)
                        .keyboardType(.numberPad)
                    TextField("País de origem", text: $country)
                    TextField("Edição (ex: 1ª prensagem, Reedição, Bootleg)", text: $edition)
                }

                Section("Estado de conservação") {
                    Picker("Capa", selection: $coverCondition) {
                        ForEach(RecordCondition.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    Picker("Mídia", selection: $mediaCondition) {
                        ForEach(RecordCondition.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    Picker("Estado", selection: $status) {
                        ForEach(RecordStatus.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                }

                if store.appMode == .seller {
                    Section("Valores e venda") {
                        TextField("Preço de custo (R$)", text: $costPrice)
                            .keyboardType(.decimalPad)
                        TextField("Preço de venda (R$)", text: $salePrice)
                            .keyboardType(.decimalPad)
                        if status == .sold || status == .reserved {
                            TextField("Comprador / Interessado", text: $buyerName)
                        }
                    }
                }

                Section("Faixas (Tracklist)") {
                    TextField("Lista de músicas (preenchida pela contracapa ou digitada)...", text: $tracklist, axis: .vertical)
                        .lineLimit(3...8)
                }

                Section("Observações / Encarte") {
                    TextField("Detalhes, créditos, riscos, observações...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    Button(action: saveRecord) {
                        HStack {
                            Spacer()
                            Text("Guardar disco")
                                .font(.headline)
                            Spacer()
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty && artist.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Novo disco")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") {
                        dismissKeyboard()
                    }
                    .font(.body.weight(.semibold))
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                loadPhoto(item: newItem, tag: selectedTag)
            }
            .sheet(isPresented: $showingMBResults) {
                NavigationStack {
                    List(mbResults) { item in
                        Button {
                            applyMBResult(item)
                            showingMBResults = false
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title)
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                Text(item.artist)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                HStack(spacing: 8) {
                                    if !item.year.isEmpty { Text(item.year) }
                                    if !item.country.isEmpty { Text(item.country) }
                                    if !item.label.isEmpty { Text(item.label) }
                                    if !item.catalogNumber.isEmpty { Text("Cat# \(item.catalogNumber)") }
                                }
                                .font(.caption)
                                .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .navigationTitle("Escolha a edição")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fechar") { showingMBResults = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .alert("Disco guardado", isPresented: $showingSavedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("O disco foi gravado no seu catálogo.")
            }
        }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func applyMBResult(_ item: MBSearchResult) {
        if !item.artist.isEmpty { artist = item.artist }
        if !item.title.isEmpty { title = item.title }
        if !item.year.isEmpty { year = item.year }
        if !item.country.isEmpty { country = item.country }
        if !item.label.isEmpty { label = item.label }
        if !item.catalogNumber.isEmpty { catalogNumber = item.catalogNumber }
        if !item.barcode.isEmpty { barcode = item.barcode }
        mbMessage = "Dados aplicados: \(item.artist) — \(item.title)."
    }

    private func searchMusicBrainz() async {
        dismissKeyboard()
        let typed = mbQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let query: String
        if !typed.isEmpty {
            let digitsOnly = typed.allSatisfy { $0.isNumber }
            query = (digitsOnly && typed.count >= 8) ? "barcode:\(typed)" : typed
        } else if !barcode.isEmpty {
            query = "barcode:\(barcode)"
        } else if !catalogNumber.isEmpty {
            query = "catno:\(catalogNumber)"
        } else {
            query = "\(artist) \(title)".trimmingCharacters(in: .whitespaces)
        }

        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://musicbrainz.org/ws/2/release/?query=\(encoded)&fmt=json&limit=10") else {
            mbMessage = "Consulta inválida."
            return
        }

        isSearchingMB = true
        mbMessage = ""

        var request = URLRequest(url: url)
        request.setValue("MidiaInteligente/1.0 (https://github.com)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let releases = json["releases"] as? [[String: Any]] else {
                isSearchingMB = false
                mbMessage = "Nenhum resultado encontrado."
                return
            }

            let parsed: [MBSearchResult] = releases.compactMap { rel in
                guard let id = rel["id"] as? String,
                      let rTitle = rel["title"] as? String else { return nil }

                let credits = rel["artist-credit"] as? [[String: Any]] ?? []
                let rArtist = credits.compactMap { $0["name"] as? String }.joined(separator: ", ")

                let rawDate = rel["date"] as? String ?? ""
                let rYear = rawDate.count >= 4 ? String(rawDate.prefix(4)) : rawDate
                let rCountry = rel["country"] as? String ?? ""
                let rBarcode = rel["barcode"] as? String ?? ""

                var rLabel = ""
                var rCat = ""
                if let labelInfos = rel["label-info"] as? [[String: Any]], let first = labelInfos.first {
                    rCat = first["catalog-number"] as? String ?? ""
                    if let lbl = first["label"] as? [String: Any] {
                        rLabel = lbl["name"] as? String ?? ""
                    }
                }

                return MBSearchResult(
                    id: id,
                    title: rTitle,
                    artist: rArtist,
                    year: rYear,
                    country: rCountry,
                    label: rLabel,
                    catalogNumber: rCat,
                    barcode: rBarcode
                )
            }

            isSearchingMB = false
            if parsed.isEmpty {
                mbMessage = "Nenhuma edição encontrada para '\(query)'."
            } else {
                mbResults = parsed
                showingMBResults = true
            }
        } catch {
            isSearchingMB = false
            mbMessage = "Erro na busca: \(error.localizedDescription)"
        }
    }

    private func loadPhoto(item: PhotosPickerItem?, tag: PhotoTag) {
        Task {
            guard let item,
                  let data = try? await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: data),
                  let compressed = uiImage.compressedForCatalog() else { return }

            await MainActor.run {
                photos.append(RecordPhoto(tag: tag, imageData: compressed))
                pickerItem = nil
            }

            detectBarcode(from: uiImage)
            if tag != .detail {
                recognizeText(from: uiImage, tag: tag)
            } else {
                await MainActor.run {
                    ocrMessage = "Foto de detalhe salva (OCR ignorado)."
                }
            }
        }
    }

    private func detectBarcode(from image: UIImage) {
        guard let cgImage = image.cgImage else { return }
        let request = VNDetectBarcodesRequest { request, _ in
            let results = request.results as? [VNBarcodeObservation] ?? []
            if let value = results.first?.payloadStringValue, !value.isEmpty {
                DispatchQueue.main.async {
                    if self.barcode.isEmpty {
                        self.barcode = value
                        self.mbQuery = value
                        self.ocrMessage = "Código de barras detetado: \(value). Toque em Buscar no MusicBrainz."
                    }
                }
            }
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    private func recognizeText(from image: UIImage, tag: PhotoTag) {
        guard let cgImage = image.cgImage else { return }
        isReadingOCR = true

        let request = VNRecognizeTextRequest { request, error in
            DispatchQueue.main.async {
                self.isReadingOCR = false
                if let error = error {
                    self.ocrMessage = "Não foi possível ler: \(error.localizedDescription)"
                    return
                }
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { $0.count > 1 }

                if lines.isEmpty {
                    if self.ocrMessage.isEmpty {
                        self.ocrMessage = "Sem texto detetado nesta imagem."
                    }
                    return
                }

                let fullText = lines.joined(separator: "\n")
                self.applySmartExtraction(from: fullText)

                switch tag {
                case .cover:
                    if self.artist.isEmpty { self.artist = lines[0] }
                    if self.title.isEmpty && lines.count > 1 { self.title = lines[1] }
                    self.ocrMessage = "Capa lida (\(lines.count) linhas)."
                case .label:
                    self.notes = self.notes.isEmpty ? "[Selo]\n" + fullText : self.notes + "\n\n[Selo]\n" + fullText
                    self.ocrMessage = "Selo lido (\(lines.count) linhas)."
                case .backCover:
                    self.tracklist = self.tracklist.isEmpty ? fullText : self.tracklist + "\n" + fullText
                    self.ocrMessage = "Contracapa lida (\(lines.count) linhas)."
                case .gatefold, .insert1, .insert2, .obi:
                    let header = "[\(tag.rawValue)]\n"
                    self.notes = self.notes.isEmpty ? header + fullText : self.notes + "\n\n" + header + fullText
                    self.ocrMessage = "\(tag.rawValue) lido (\(lines.count) linhas)."
                case .detail:
                    break
                }
            }
        }
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["pt-BR", "pt-PT", "en-US"]

        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    private func applySmartExtraction(from text: String) {
        if year.isEmpty, let foundYear = extractYear(from: text) {
            year = foundYear
        }
        if catalogNumber.isEmpty, let foundCat = extractCatalogNumber(from: text) {
            catalogNumber = foundCat
        }
        if label.isEmpty, let foundLabel = extractLabel(from: text) {
            label = foundLabel
        }
        if country.isEmpty, let foundCountry = extractCountry(from: text) {
            country = foundCountry
        }
    }

    private func extractYear(from text: String) -> String? {
        let copyrightPattern = #"(?:\(P\)|\(C\)|©|℗)\s*(19[5-9]\d|20[0-2]\d)"#
        if let regex = try? NSRegularExpression(pattern: copyrightPattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range(at: 1), in: text) {
            return String(text[range])
        }

        let pattern = #"\b(19[5-9]\d|20[0-2]\d)\b"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range, in: text) {
            return String(text[range])
        }
        return nil
    }

    private func extractCatalogNumber(from text: String) -> String? {
        let patterns = [
            #"\b\d{3}\.\d{4}(?:-[A-Z0-9]+)?\b"#,
            #"\b[A-Z]{2,5}[-\s]?\d{3,5}(?:-[A-Z0-9]+)?\b"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range, in: text) {
                let candidate = String(text[range]).trimmingCharacters(in: .whitespaces)
                if candidate.count >= 6 {
                    return candidate
                }
            }
        }
        return nil
    }

    private func extractLabel(from text: String) -> String? {
        let lower = text.lowercased()
        let knownLabels = [
            ("megaforce", "Megaforce Records"),
            ("black mark", "Black Mark"),
            ("roadrunner", "Roadrunner Records"),
            ("cogumelo", "Cogumelo Records"),
            ("nuclear blast", "Nuclear Blast"),
            ("polygram", "PolyGram"),
            ("cbs", "CBS"),
            ("rge", "RGE"),
            ("emi", "EMI"),
            ("warner", "Warner"),
            ("sony", "Sony Music"),
            ("universal", "Universal Music"),
            ("elektra", "Elektra")
        ]
        for (keyword, displayName) in knownLabels {
            if lower.contains(keyword) {
                return displayName
            }
        }
        return nil
    }

    private func extractCountry(from text: String) -> String? {
        let lower = text.lowercased()
        if lower.contains("c.g.c") || lower.contains("cgc") || lower.contains("indústria brasileira") || lower.contains("industria brasileira") || lower.contains("brazil") || lower.contains("brasil") {
            return "Brasil"
        }
        if lower.contains("sweden") { return "Suécia" }
        if lower.contains("germany") || lower.contains("west germany") { return "Alemanha" }
        if lower.contains("japan") { return "Japão" }
        if lower.contains("england") || lower.contains("made in uk") { return "Reino Unido" }
        if lower.contains("made in usa") || lower.contains("u.s.a.") { return "EUA" }
        return nil
    }

    private func saveRecord() {
        dismissKeyboard()

        let parsedCost = Double(costPrice.replacingOccurrences(of: ",", with: ".")) ?? 0
        let parsedSale = Double(salePrice.replacingOccurrences(of: ",", with: ".")) ?? 0

        let record = VinylRecord(
            title: title.trimmingCharacters(in: .whitespaces),
            artist: artist.trimmingCharacters(in: .whitespaces),
            year: year.trimmingCharacters(in: .whitespaces),
            label: label.trimmingCharacters(in: .whitespaces),
            genre: genre.trimmingCharacters(in: .whitespaces),
            format: format,
            catalogNumber: catalogNumber.trimmingCharacters(in: .whitespaces),
            barcode: barcode.trimmingCharacters(in: .whitespaces),
            country: country.trimmingCharacters(in: .whitespaces),
            edition: edition.trimmingCharacters(in: .whitespaces),
            tracklist: tracklist.trimmingCharacters(in: .whitespaces),
            coverCondition: coverCondition,
            mediaCondition: mediaCondition,
            status: status,
            costPrice: parsedCost,
            salePrice: parsedSale,
            buyerName: buyerName.trimmingCharacters(in: .whitespaces),
            notes: notes.trimmingCharacters(in: .whitespaces),
            dateSold: status == .sold ? Date() : nil,
            photos: photos
        )
        store.add(record)

        title = ""
        artist = ""
        year = ""
        label = ""
        genre = ""
        catalogNumber = ""
        barcode = ""
        country = ""
        edition = ""
        tracklist = ""
        costPrice = ""
        salePrice = ""
        buyerName = ""
        notes = ""
        photos = []
        pickerItem = nil
        selectedTag = .cover
        ocrMessage = ""
        mbQuery = ""
        mbMessage = ""
        showingSavedAlert = true
    }
}
