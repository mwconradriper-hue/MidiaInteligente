import SwiftUI
import PhotosUI
import Vision
import UIKit

enum PressingPreference: String, CaseIterable, Identifiable {
    case auto = "Automático"
    case brazil = "Brasil (Nacional)"
    case imported = "Importada"
    var id: String { rawValue }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImagePicked: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            picker.sourceType = .camera
        } else {
            picker.sourceType = .photoLibrary
        }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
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

    // Preferência de prensagem para a busca automática
    @State private var pressingPreference: PressingPreference = .brazil

    // Valores, venda e consignação
    @State private var costPrice = ""
    @State private var salePrice = ""         // Preço divulgado / anunciado
    @State private var soldPrice = ""         // Preço vendido
    @State private var receivedAmount = ""    // Valor recebido
    @State private var selectedConsigneeId: UUID? = nil
    @State private var buyerName = ""
    @State private var notes = ""

    @State private var photos: [RecordPhoto] = []
    @State private var selectedTag: PhotoTag = .cover
    @State private var pickerItem: PhotosPickerItem?
    @State private var showingCamera = false

    @State private var isReadingOCR = false
    @State private var ocrMessage = ""
    @State private var showingSavedAlert = false

    // Gemini IA & Cover Art
    @State private var isAnalyzingAI = false
    @State private var aiMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Identificação rápida (Nome ou Capa)") {
                    TextField("Artista / Banda", text: $artist)
                    TextField("Título do álbum", text: $title)

                    Picker("Prensagem", selection: $pressingPreference) {
                        ForEach(PressingPreference.allCases) { pref in
                            Text(pref.rawValue).tag(pref)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 12) {
                        Button {
                            showingCamera = true
                        } label: {
                            Label("Câmera (\(selectedTag.rawValue))", systemImage: "camera.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Label("Fototeca", systemImage: "photo.on.rectangle")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 2)

                    Button {
                        Task { await identifyWithGemini() }
                    } label: {
                        HStack {
                            Spacer()
                            if isAnalyzingAI {
                                ProgressView()
                                    .padding(.trailing, 6)
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text(isAnalyzingAI ? "Buscando dados..." : "Identificar com Gemini (IA)")
                                .font(.headline)
                            Spacer()
                        }
                    }
                    .disabled(isAnalyzingAI || (photos.isEmpty && artist.trimmingCharacters(in: .whitespaces).isEmpty && title.trimmingCharacters(in: .whitespaces).isEmpty))

                    if !aiMessage.isEmpty {
                        Text(aiMessage)
                            .font(.caption)
                            .foregroundColor(
                                aiMessage.contains("alto tráfego") ||
                                aiMessage.contains("demorou mais") ||
                                aiMessage.contains("Não foi possível") ||
                                aiMessage.contains("Configure")
                                ? .orange : .secondary
                            )
                    }
                }

                Section("Fotos (\(photos.count))") {
                    Picker("Tipo da próxima foto", selection: $selectedTag) {
                        ForEach(PhotoTag.allCases) { tag in
                            Text(tag.rawValue).tag(tag)
                        }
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
                    } else {
                        Text("Adicione fotos acima (incluindo o selo ou contracapa para maior precisão na edição) ou use a busca do Gemini.")
                            .font(.caption)
                            .foregroundColor(.secondary)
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

                Section("Dados do álbum") {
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
                    TextField("Edição (ex: 1ª prensagem BR, Reedição, Bootleg)", text: $edition)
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
                }

                Section("Área de venda e consignação") {
                    Picker("Estado", selection: $status) {
                        ForEach(RecordStatus.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }

                    TextField("Preço de custo / pago (R$)", text: $costPrice)
                        .keyboardType(.decimalPad)

                    TextField("Preço divulgado (R$)", text: $salePrice)
                        .keyboardType(.decimalPad)

                    if !store.consignees.isEmpty {
                        Picker("Consignação com", selection: $selectedConsigneeId) {
                            Text("Nenhuma").tag(Optional<UUID>.none)
                            ForEach(store.consignees) { consignee in
                                Text(consignee.tradeName).tag(Optional<UUID>.some(consignee.id))
                            }
                        }
                    } else {
                        Text("Cadastre parceiros em Ajustes > Consignados e parceiros para vincular consignação.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    if status == .sold || status == .reserved || status == .consigned || selectedConsigneeId != nil {
                        TextField("Preço vendido (R$)", text: $soldPrice)
                            .keyboardType(.decimalPad)

                        TextField("Valor recebido (R$)", text: $receivedAmount)
                            .keyboardType(.decimalPad)

                        TextField("Comprador / Interessado", text: $buyerName)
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
            .sheet(isPresented: $showingCamera) {
                CameraPicker { image in
                    processPickedImage(image, tag: selectedTag)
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

    private func resizeForAI(data: Data, maxDimension: CGFloat = 600, quality: CGFloat = 0.5) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide = max(image.size.width, image.size.height)
        let scale = maxSide > maxDimension ? (maxDimension / maxSide) : 1.0
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    private func cleanForSearch(_ text: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(.whitespaces)
        let filteredScalars = text.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character(" ") }
        let collapsed = String(filteredScalars)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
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

        let pressingInstruction: String
        switch pressingPreference {
        case .brazil:
            pressingInstruction = "IMPORTANTE: O usuário informou que esta cópia é uma prensagem NACIONAL (BRASIL). Priorize o selo/gravadora brasileiro, ano de lançamento no Brasil, país \"Brasil\" e número de catálogo nacional."
        case .imported:
            pressingInstruction = "IMPORTANTE: O usuário informou que esta cópia é uma prensagem IMPORTADA (não brasileira). Priorize a edição original estrangeira."
        case .auto:
            pressingInstruction = "Identifique a prensagem pelas imagens (selo/CGC/texto na contracapa) ou, se não houver pista, a edição mais conhecida."
        }

        let promptText = """
        Você é um especialista em catalogação de discos de vinil e CDs no Brasil.
        Identifique o álbum usando as imagens enviadas (se houver) e/ou estas pistas:
        Artista informado: "\(artist)"
        Álbum informado: "\(title)"
        Selo informado: "\(label)"
        Código de barras: "\(barcode)"
        Nº de catálogo: "\(catalogNumber)"

        \(pressingInstruction)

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

        let preferredPhotos = photos.prefix(2)
        for photo in preferredPhotos {
            let payloadData = resizeForAI(data: photo.imageData) ?? photo.imageData
            let base64 = payloadData.base64EncodedString()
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
                "temperature": 0.1
            ]
        ]

        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            isAnalyzingAI = false
            aiMessage = "Não foi possível iniciar a busca automática agora. Tente novamente ou preencha os dados manualmente."
            return
        }

        let models = ["gemini-flash-latest", "gemini-flash-lite-latest"]
        var lastError = "Não foi possível concluir a busca automática agora. Tente novamente em alguns segundos ou preencha os dados manualmente."

        for (index, modelName) in models.enumerated() {
            if index > 0 {
                aiMessage = "Servidor com alto tráfego, tentando uma rota mais rápida..."
            }

            guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(modelName):generateContent?key=\(apiKey)") else {
                continue
            }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 25
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = httpBody

            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                    if http.statusCode == 503 || http.statusCode == 429 || http.statusCode == 404 {
                        lastError = "O serviço de busca está com alto tráfego no momento. Tente novamente em alguns segundos ou preencha os dados manualmente."
                        continue
                    }
                    isAnalyzingAI = false
                    aiMessage = "Não foi possível concluir a busca automática agora. Tente novamente mais tarde ou preencha os dados manualmente."
                    return
                }

                guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let candidates = json["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let respParts = content["parts"] as? [[String: Any]],
                      let rawText = respParts.first?["text"] as? String else {
                    lastError = "Não foi possível ler os dados retornados. Tente novamente ou preencha manualmente."
                    continue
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
                    aiMessage = "Dados preenchidos! Consultando MusicBrainz..."

                    await fetchMissingArtworkAndMetadata(artist: artist, title: title)
                    isAnalyzingAI = false
                    return
                } else {
                    lastError = "Não foi possível ler os dados retornados. Tente novamente ou preencha manualmente."
                }
            } catch {
                lastError = "A busca demorou mais que o esperado. Verifique sua internet e tente novamente, ou preencha os dados manualmente."
                continue
            }
        }

        isAnalyzingAI = false
        aiMessage = lastError
    }

    private func fetchMissingArtworkAndMetadata(artist: String, title: String) async {
        let searchArtist = cleanForSearch(artist)
        let searchTitle = cleanForSearch(title)

        let baseQuery = "artist:\"\(searchArtist)\" AND release:\"\(searchTitle)\""
        let countryFilter = (pressingPreference == .brazil) ? " AND country:BR" : ""
        let queryRaw = baseQuery + countryFilter

        guard !searchArtist.isEmpty, !searchTitle.isEmpty,
              let encoded = queryRaw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let mbURL = URL(string: "https://musicbrainz.org/ws/2/release/?query=\(encoded)&fmt=json&limit=8") else {
            aiMessage = "Identificado pelo Gemini!"
            return
        }

        var mbReq = URLRequest(url: mbURL)
        mbReq.setValue("MidiaInteligente/18.0 (ios-app)", forHTTPHeaderField: "User-Agent")
        mbReq.timeoutInterval = 10

        do {
            let (data, _) = try await URLSession.shared.data(for: mbReq)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let releases = json["releases"] as? [[String: Any]], !releases.isEmpty else {
                aiMessage = "Identificado pelo Gemini! (Sem imagens encontradas no acervo.)"
                return
            }

            if let first = releases.first {
                await MainActor.run {
                    if self.year.isEmpty, let date = first["date"] as? String, date.count >= 4 {
                        self.year = String(date.prefix(4))
                    }
                    if self.country.isEmpty, let c = first["country"] as? String, !c.isEmpty {
                        self.country = c
                    }
                    if self.barcode.isEmpty, let b = first["barcode"] as? String, !b.isEmpty {
                        self.barcode = b
                    }
                    if let labelInfo = (first["label-info"] as? [[String: Any]])?.first {
                        if self.catalogNumber.isEmpty, let cat = labelInfo["catalog-number"] as? String, !cat.isEmpty {
                            self.catalogNumber = cat
                        }
                        if self.label.isEmpty, let lbl = labelInfo["label"] as? [String: Any], let name = lbl["name"] as? String, !name.isEmpty {
                            self.label = name
                        }
                    }
                }
            }

            let hasCover = photos.contains(where: { $0.tag == .cover })
            let hasBack = photos.contains(where: { $0.tag == .backCover })
            guard !hasCover || !hasBack else {
                aiMessage = "Identificado com sucesso pelo Gemini!"
                return
            }

            var addedCount = 0
            for release in releases {
                guard let mbid = release["id"] as? String else { continue }

                if !hasCover && !photos.contains(where: { $0.tag == .cover }) {
                    if let frontData = await downloadCoverArt(mbid: mbid, side: "front-500") {
                        await MainActor.run {
                            photos.insert(RecordPhoto(tag: .cover, imageData: frontData), at: 0)
                        }
                        addedCount += 1
                    }
                }

                if !hasBack && !photos.contains(where: { $0.tag == .backCover }) {
                    if let backData = await downloadCoverArt(mbid: mbid, side: "back-500") {
                        await MainActor.run {
                            photos.append(RecordPhoto(tag: .backCover, imageData: backData))
                        }
                        addedCount += 1
                    }
                }

                if photos.contains(where: { $0.tag == .cover }) && photos.contains(where: { $0.tag == .backCover }) {
                    break
                }
            }

            if addedCount > 0 {
                aiMessage = "Identificado pelo Gemini + \(addedCount) imagem(ns) do acervo!"
            } else {
                aiMessage = "Identificado pelo Gemini! (Sem imagens extras no acervo.)"
            }
        } catch {
            aiMessage = "Identificado pelo Gemini! (Não foi possível consultar o acervo.)"
        }
    }

    private func downloadCoverArt(mbid: String, side: String) async -> Data? {
        guard let url = URL(string: "https://coverartarchive.org/release/\(mbid)/\(side)") else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let img = UIImage(data: data),
                  let compressed = img.compressedForCatalog() else { return nil }
            return compressed
        } catch {
            return nil
        }
    }

    private func loadPhoto(item: PhotosPickerItem?, tag: PhotoTag) {
        Task {
            guard let item,
                  let data = try? await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: data) else { return }
            await MainActor.run {
                processPickedImage(uiImage, tag: tag)
                pickerItem = nil
            }
        }
    }

    private func processPickedImage(_ uiImage: UIImage, tag: PhotoTag) {
        guard let compressed = uiImage.compressedForCatalog() else { return }
        photos.append(RecordPhoto(tag: tag, imageData: compressed))
        detectBarcode(from: uiImage)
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
        let parsedAdvertised = Double(salePrice.replacingOccurrences(of: ",", with: ".")) ?? 0
        let parsedSold = Double(soldPrice.replacingOccurrences(of: ",", with: ".")) ?? 0
        let parsedReceived = Double(receivedAmount.replacingOccurrences(of: ",", with: ".")) ?? 0

        let finalSalePrice = parsedSold > 0 ? parsedSold : parsedAdvertised

        var extraDetails: [String] = []
        if parsedAdvertised > 0 && parsedSold > 0 && parsedAdvertised != parsedSold {
            extraDetails.append("Preço divulgado: R$ \(String(format: "%.2f", parsedAdvertised))")
        }

        var combinedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extraDetails.isEmpty {
            let summaryBlock = extraDetails.joined(separator: "\n")
            combinedNotes = combinedNotes.isEmpty ? summaryBlock : "\(combinedNotes)\n\n\(summaryBlock)"
        }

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
            salePrice: finalSalePrice,
            amountReceived: parsedReceived,
            consignedToId: selectedConsigneeId,
            buyerName: buyerName.trimmingCharacters(in: .whitespaces),
            notes: combinedNotes,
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
        soldPrice = ""
        receivedAmount = ""
        selectedConsigneeId = nil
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
