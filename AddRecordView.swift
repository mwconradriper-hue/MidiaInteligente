import SwiftUI
import PhotosUI
import Vision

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

    // Gemini IA
    @State private var isAnalyzingAI = false
    @State private var aiMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Fotos (Capa, Selo, Contracapa...)") {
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
                        ProgressView("Lendo código de barras...")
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
                        Task { await identifyWithGemini() }
                    } label: {
                        HStack {
                            if isAnalyzingAI {
                                ProgressView()
                                    .padding(.trailing, 4)
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text(isAnalyzingAI ? "Identificando com Gemini..." : "Identificar com Gemini (IA)")
                                .font(.headline)
                        }
                    }
                    .disabled(isAnalyzingAI || (photos.isEmpty && artist.trimmingCharacters(in: .whitespaces).isEmpty && title.trimmingCharacters(in: .whitespaces).isEmpty))

                    if !aiMessage.isEmpty {
                        Text(aiMessage)
                            .font(.caption)
                            .foregroundColor(aiMessage.contains("Erro") || aiMessage.contains("Configure") ? .orange : .secondary)
                    }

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
                    TextField("Lista de músicas...", text: $tracklist, axis: .vertical)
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

    private func identifyWithGemini() async {
        dismissKeyboard()
        let apiKey = store.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else {
            aiMessage = "Configure sua chave gratuita do Gemini em Ajustes."
            return
        }

        isAnalyzingAI = true
        aiMessage = ""

        let promptText = """
        Você é um especialista em catalogação de discos de vinil e CDs.
        Identifique o álbum usando as imagens enviadas (se houver) e/ou estas pistas:
        Artista informado: "\(artist)"
        Álbum informado: "\(title)"
        Código de barras: "\(barcode)"
        Nº de catálogo: "\(catalogNumber)"

        Responda APENAS com um objeto JSON válido, sem texto extra e sem crases markdown, exatamente com estas chaves:
        {
          "artist": "",
          "title": "",
          "year": "",
          "label": "",
          "genre": "",
          "catalogNumber": "",
          "country": "",
          "edition": "",
          "tracklist": ""
        }
        Em "tracklist", liste as músicas separadas por quebra de linha (\\n).
        Se não tiver certeza de algum campo, deixe como string vazia "".
        """

        var parts: [[String: Any]] = [["text": promptText]]

        // Envia até 3 fotos (Capa, Selo, Contracapa) para o Gemini identificar com precisão
        let preferredPhotos = photos.prefix(3)
        for photo in preferredPhotos {
            let base64 = photo.imageData.base64EncodedString()
            parts.append([
                "inline_data": [
                    "mime_type": "image/jpeg",
                    "data": base64
                ]
            ])
        }

        let body: [String: Any] = [
            "contents": [["parts": parts]],
            "generationConfig": [
                "responseMimeType": "application/json",
                "temperature": 0.2
            ]
        ]

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=\(apiKey)"),
              let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            isAnalyzingAI = false
            aiMessage = "Erro ao montar a requisição."
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = httpBody

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                let serverError = String(data: data, encoding: .utf8) ?? ""
                isAnalyzingAI = false
                aiMessage = "Erro Gemini (HTTP \(http.statusCode)): \(serverError.prefix(160))"
                return
            }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let candidates = json["candidates"] as? [[String: Any]],
                  let content = candidates.first?["content"] as? [String: Any],
                  let respParts = content["parts"] as? [[String: Any]],
                  let rawText = respParts.first?["text"] as? String else {
                isAnalyzingAI = false
                aiMessage = "Não foi possível interpretar a resposta do Gemini."
                return
            }

            let cleaned = rawText
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if let jsonData = cleaned.data(using: .utf8),
               let parsed = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] {
                if let v = parsed["artist"] as? String, !v.isEmpty { artist = v }
                if let v = parsed["title"] as? String, !v.isEmpty { title = v }
                if let v = parsed["year"] as? String, !v.isEmpty { year = v }
                if let v = parsed["label"] as? String, !v.isEmpty { label = v }
                if let v = parsed["genre"] as? String, !v.isEmpty { genre = v }
                if let v = parsed["catalogNumber"] as? String, !v.isEmpty { catalogNumber = v }
                if let v = parsed["country"] as? String, !v.isEmpty { country = v }
                if let v = parsed["edition"] as? String, !v.isEmpty { edition = v }
                if let v = parsed["tracklist"] as? String, !v.isEmpty { tracklist = v }
                aiMessage = "Identificado com sucesso pelo Gemini!"
            } else {
                aiMessage = "Resposta recebida, mas fora do formato JSON."
            }
            isAnalyzingAI = false
        } catch {
            isAnalyzingAI = false
            aiMessage = "Erro de conexão: \(error.localizedDescription)"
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
                        self.ocrMessage = "Código de barras detetado: \(value)."
                    }
                }
            }
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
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
        aiMessage = ""
        showingSavedAlert = true
    }
}
