import SwiftUI
import PhotosUI
import Vision

enum PhotoSlot {
    case cover
    case backCover
    case insert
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

    @State private var coverItem: PhotosPickerItem?
    @State private var backCoverItem: PhotosPickerItem?
    @State private var insertItem: PhotosPickerItem?

    @State private var coverImageData: Data?
    @State private var backCoverImageData: Data?
    @State private var insertImageData: Data?

    @State private var isReadingOCR = false
    @State private var ocrMessage = ""
    @State private var showingSavedAlert = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Fotos e leitura automática (OCR)") {
                    HStack(spacing: 12) {
                        photoSlotView(title: "Capa", data: coverImageData, selection: $coverItem)
                        photoSlotView(title: "Contracapa", data: backCoverImageData, selection: $backCoverItem)
                        photoSlotView(title: "Encarte", data: insertImageData, selection: $insertItem)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)

                    if isReadingOCR {
                        ProgressView("A ler texto da imagem...")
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
                    TextField("Nº de catálogo (ex: ULP-001)", text: $catalogNumber)
                    TextField("Código de barras", text: $barcode)
                        .keyboardType(.numberPad)
                    TextField("País de origem", text: $country)
                    TextField("Edição (ex: 1ª prensagem, Reedição)", text: $edition)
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
            .navigationTitle("Novo disco")
            .onChange(of: coverItem) { _, newItem in
                loadPhoto(item: newItem, slot: .cover)
            }
            .onChange(of: backCoverItem) { _, newItem in
                loadPhoto(item: newItem, slot: .backCover)
            }
            .onChange(of: insertItem) { _, newItem in
                loadPhoto(item: newItem, slot: .insert)
            }
            .alert("Disco guardado", isPresented: $showingSavedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("O disco foi adicionado ao seu catálogo.")
            }
        }
    }

    private func photoSlotView(title: String, data: Data?, selection: Binding<PhotosPickerItem?>) -> some View {
        PhotosPicker(selection: selection, matching: .images) {
            VStack(spacing: 6) {
                if let data, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.secondary.opacity(0.15))
                            .frame(width: 96, height: 96)
                        Image(systemName: "camera.fill")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }
                }
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundColor(.primary)
            }
        }
        .buttonStyle(.plain)
    }

    private func loadPhoto(item: PhotosPickerItem?, slot: PhotoSlot) {
        Task {
            guard let item,
                  let data = try? await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: data) else { return }
            let compressed = uiImage.jpegData(compressionQuality: 0.65)
            await MainActor.run {
                switch slot {
                case .cover: self.coverImageData = compressed
                case .backCover: self.backCoverImageData = compressed
                case .insert: self.insertImageData = compressed
                }
            }
            recognizeText(from: uiImage, slot: slot)
        }
    }

    private func recognizeText(from image: UIImage, slot: PhotoSlot) {
        guard let cgImage = image.cgImage else { return }
        isReadingOCR = true
        ocrMessage = ""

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
                    self.ocrMessage = "Sem texto detetado nesta imagem."
                    return
                }

                let fullText = lines.joined(separator: "\n")

                switch slot {
                case .cover:
                    if self.artist.isEmpty { self.artist = lines[0] }
                    if self.title.isEmpty && lines.count > 1 { self.title = lines[1] }
                    self.ocrMessage = "Capa lida (\(lines.count) linhas). Use o botão Inverter se precisar."
                case .backCover:
                    if self.year.isEmpty, let foundYear = self.extractYear(from: fullText) {
                        self.year = foundYear
                    }
                    if self.tracklist.isEmpty {
                        self.tracklist = fullText
                    } else {
                        self.tracklist += "\n" + fullText
                    }
                    self.ocrMessage = "Contracapa lida (\(lines.count) linhas). Ano/faixas preenchidos."
                case .insert:
                    if self.year.isEmpty, let foundYear = self.extractYear(from: fullText) {
                        self.year = foundYear
                    }
                    if self.notes.isEmpty {
                        self.notes = fullText
                    } else {
                        self.notes += "\n\n[Encarte]\n" + fullText
                    }
                    self.ocrMessage = "Encarte lido (\(lines.count) linhas). Texto adicionado às observações."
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

    private func extractYear(from text: String) -> String? {
        let pattern = #"\b(19[5-9]\d|20[0-2]\d)\b"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range, in: text) {
            return String(text[range])
        }
        return nil
    }

    private func saveRecord() {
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
            coverImageData: coverImageData,
            backCoverImageData: backCoverImageData,
            insertImageData: insertImageData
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
        coverImageData = nil
        backCoverImageData = nil
        insertImageData = nil
        coverItem = nil
        backCoverItem = nil
        insertItem = nil
        ocrMessage = ""
        showingSavedAlert = true
    }
}
