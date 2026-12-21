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
    @State private var condition: RecordCondition = .veryGoodPlus
    @State private var status: RecordStatus = .available
    @State private var costPrice = ""
    @State private var salePrice = ""
    @State private var buyerName = ""
    @State private var notes = ""

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var coverImageData: Data?
    @State private var isReadingOCR = false
    @State private var ocrMessage = ""
    @State private var showingSavedAlert = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Capa e leitura automática") {
                    HStack(spacing: 16) {
                        if let data = coverImageData, let uiImage = UIImage(data: data) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 90, height: 90)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        } else {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.secondary.opacity(0.15))
                                    .frame(width: 90, height: 90)
                                Image(systemName: "photo.on.rectangle")
                                    .font(.title2)
                                    .foregroundColor(.secondary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Label("Escolher foto da capa", systemImage: "camera")
                            }
                            if isReadingOCR {
                                ProgressView("A ler texto da capa...")
                                    .font(.caption)
                            } else if !ocrMessage.isEmpty {
                                Text(ocrMessage)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }

                Section("Dados do disco") {
                    TextField("Título do álbum", text: $title)
                    TextField("Artista / Banda", text: $artist)
                    TextField("Ano", text: $year)
                        .keyboardType(.numberPad)
                    TextField("Selo / Gravadora", text: $label)
                    TextField("Género", text: $genre)
                    Picker("Conservação", selection: $condition) {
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

                Section("Observações") {
                    TextField("Detalhes da prensa, encarte, riscos...", text: $notes, axis: .vertical)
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
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    guard let newItem,
                          let data = try? await newItem.loadTransferable(type: Data.self),
                          let uiImage = UIImage(data: data) else { return }
                    await MainActor.run {
                        self.coverImageData = uiImage.jpegData(compressionQuality: 0.7)
                    }
                    recognizeText(from: uiImage)
                }
            }
            .alert("Disco guardado", isPresented: $showingSavedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("O disco foi adicionado ao seu catálogo.")
            }
        }
    }

    private func recognizeText(from image: UIImage) {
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
                    self.ocrMessage = "Sem texto detetado. Preencha manualmente."
                } else {
                    if self.artist.isEmpty { self.artist = lines[0] }
                    if self.title.isEmpty && lines.count > 1 { self.title = lines[1] }
                    self.ocrMessage = "Texto lido da capa (\(lines.count) linhas)."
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

    private func saveRecord() {
        let parsedCost = Double(costPrice.replacingOccurrences(of: ",", with: ".")) ?? 0
        let parsedSale = Double(salePrice.replacingOccurrences(of: ",", with: ".")) ?? 0

        let record = VinylRecord(
            title: title.trimmingCharacters(in: .whitespaces),
            artist: artist.trimmingCharacters(in: .whitespaces),
            year: year.trimmingCharacters(in: .whitespaces),
            label: label.trimmingCharacters(in: .whitespaces),
            genre: genre.trimmingCharacters(in: .whitespaces),
            condition: condition,
            status: status,
            costPrice: parsedCost,
            salePrice: parsedSale,
            buyerName: buyerName.trimmingCharacters(in: .whitespaces),
            notes: notes.trimmingCharacters(in: .whitespaces),
            dateSold: status == .sold ? Date() : nil,
            coverImageData: coverImageData
        )
        store.add(record)

        title = ""
        artist = ""
        year = ""
        label = ""
        genre = ""
        costPrice = ""
        salePrice = ""
        buyerName = ""
        notes = ""
        coverImageData = nil
        selectedPhotoItem = nil
        ocrMessage = ""
        showingSavedAlert = true
    }
}
