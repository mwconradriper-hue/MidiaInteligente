import Foundation
import SwiftUI

enum AppMode: String, Codable, CaseIterable, Identifiable {
    case collector = "Colecionador"
    case seller = "Vendedor"
    var id: String { rawValue }
}

enum MediaFormat: String, Codable, CaseIterable, Identifiable {
    case lp = "LP Vinil"
    case cd = "CD"
    case k7 = "K7 (Cassete)"
    case dvd = "DVD / Blu-ray"
    case other = "Outro"
    var id: String { rawValue }
}

enum RecordCondition: String, Codable, CaseIterable, Identifiable {
    case mint = "M (Lacrado)"
    case nearMint = "NM (Perfeito)"
    case veryGoodPlus = "VG+ (Excelente)"
    case veryGood = "VG (Bom)"
    case good = "G (Regular)"
    var id: String { rawValue }
}

enum RecordStatus: String, Codable, CaseIterable, Identifiable {
    case available = "Disponível"
    case reserved = "Reservado"
    case consigned = "Consignado"
    case sold = "Vendido"
    var id: String { rawValue }
}

struct Consignee: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var tradeName: String // Nome fantasia
    var phone: String = ""
    var commissionPercent: Double = 0.0
    var notes: String = ""
}

enum PhotoTag: String, Codable, CaseIterable, Identifiable {
    case cover = "Capa"
    case backCover = "Contracapa"
    case label = "Selo / Vinil"
    case gatefold = "Interior / Gatefold"
    case insert1 = "Encarte Disco 1"
    case insert2 = "Encarte Disco 2"
    case obi = "Etiqueta / OBI"
    case detail = "Detalhe / Defeito"
    var id: String { rawValue }
}

struct RecordPhoto: Identifiable, Codable {
    var id: UUID = UUID()
    var tag: PhotoTag
    var imageData: Data
}

struct VinylRecord: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var artist: String
    var year: String = ""
    var label: String = ""
    var genre: String = ""
    var format: MediaFormat = .lp
    var catalogNumber: String = ""
    var barcode: String = ""
    var country: String = ""
    var edition: String = ""
    var tracklist: String = ""
    var coverCondition: RecordCondition = .veryGoodPlus
    var mediaCondition: RecordCondition = .veryGoodPlus
    var status: RecordStatus = .available
    var costPrice: Double = 0.0
    var salePrice: Double = 0.0       // Valor total da venda
    var amountReceived: Double = 0.0  // Valor efetivamente recebido
    var consignedToId: UUID? = nil    // ID do consignado (quando status == .consigned)
    var buyerName: String = ""
    var notes: String = ""
    var dateAdded: Date = Date()
    var dateSold: Date? = nil
    var photos: [RecordPhoto] = []

    var primaryImageData: Data? {
        photos.first(where: { $0.tag == .cover })?.imageData ?? photos.first?.imageData
    }

    enum CodingKeys: String, CodingKey {
        case id, title, artist, year, label, genre, format, catalogNumber, barcode, country, edition, tracklist
        case coverCondition, mediaCondition, condition, status, costPrice, salePrice, amountReceived, consignedToId, buyerName, notes
        case dateAdded, dateSold, photos
        case coverImageData, backCoverImageData, insertImageData
    }

    init(
        id: UUID = UUID(),
        title: String,
        artist: String,
        year: String = "",
        label: String = "",
        genre: String = "",
        format: MediaFormat = .lp,
        catalogNumber: String = "",
        barcode: String = "",
        country: String = "",
        edition: String = "",
        tracklist: String = "",
        coverCondition: RecordCondition = .veryGoodPlus,
        mediaCondition: RecordCondition = .veryGoodPlus,
        status: RecordStatus = .available,
        costPrice: Double = 0.0,
        salePrice: Double = 0.0,
        amountReceived: Double = 0.0,
        consignedToId: UUID? = nil,
        buyerName: String = "",
        notes: String = "",
        dateAdded: Date = Date(),
        dateSold: Date? = nil,
        photos: [RecordPhoto] = []
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.year = year
        self.label = label
        self.genre = genre
        self.format = format
        self.catalogNumber = catalogNumber
        self.barcode = barcode
        self.country = country
        self.edition = edition
        self.tracklist = tracklist
        self.coverCondition = coverCondition
        self.mediaCondition = mediaCondition
        self.status = status
        self.costPrice = costPrice
        self.salePrice = salePrice
        self.amountReceived = amountReceived
        self.consignedToId = consignedToId
        self.buyerName = buyerName
        self.notes = notes
        self.dateAdded = dateAdded
        self.dateSold = dateSold
        self.photos = photos
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? ""
        year = try c.decodeIfPresent(String.self, forKey: .year) ?? ""
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        genre = try c.decodeIfPresent(String.self, forKey: .genre) ?? ""
        format = try c.decodeIfPresent(MediaFormat.self, forKey: .format) ?? .lp
        catalogNumber = try c.decodeIfPresent(String.self, forKey: .catalogNumber) ?? ""
        barcode = try c.decodeIfPresent(String.self, forKey: .barcode) ?? ""
        country = try c.decodeIfPresent(String.self, forKey: .country) ?? ""
        edition = try c.decodeIfPresent(String.self, forKey: .edition) ?? ""
        tracklist = try c.decodeIfPresent(String.self, forKey: .tracklist) ?? ""
        let legacyCondition = try c.decodeIfPresent(RecordCondition.self, forKey: .condition) ?? .veryGoodPlus
        coverCondition = try c.decodeIfPresent(RecordCondition.self, forKey: .coverCondition) ?? legacyCondition
        mediaCondition = try c.decodeIfPresent(RecordCondition.self, forKey: .mediaCondition) ?? legacyCondition
        status = try c.decodeIfPresent(RecordStatus.self, forKey: .status) ?? .available
        costPrice = try c.decodeIfPresent(Double.self, forKey: .costPrice) ?? 0.0
        salePrice = try c.decodeIfPresent(Double.self, forKey: .salePrice) ?? 0.0
        amountReceived = try c.decodeIfPresent(Double.self, forKey: .amountReceived) ?? 0.0
        consignedToId = try c.decodeIfPresent(UUID.self, forKey: .consignedToId)
        buyerName = try c.decodeIfPresent(String.self, forKey: .buyerName) ?? ""
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        dateAdded = try c.decodeIfPresent(Date.self, forKey: .dateAdded) ?? Date()
        dateSold = try c.decodeIfPresent(Date.self, forKey: .dateSold)

        if let decodedPhotos = try c.decodeIfPresent([RecordPhoto].self, forKey: .photos) {
            photos = decodedPhotos
        } else {
            var migrated: [RecordPhoto] = []
            if let coverData = try c.decodeIfPresent(Data.self, forKey: .coverImageData) {
                migrated.append(RecordPhoto(tag: .cover, imageData: coverData))
            }
            if let backData = try c.decodeIfPresent(Data.self, forKey: .backCoverImageData) {
                migrated.append(RecordPhoto(tag: .backCover, imageData: backData))
            }
            if let insertData = try c.decodeIfPresent(Data.self, forKey: .insertImageData) {
                migrated.append(RecordPhoto(tag: .insert1, imageData: insertData))
            }
            photos = migrated
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(artist, forKey: .artist)
        try c.encode(year, forKey: .year)
        try c.encode(label, forKey: .label)
        try c.encode(genre, forKey: .genre)
        try c.encode(format, forKey: .format)
        try c.encode(catalogNumber, forKey: .catalogNumber)
        try c.encode(barcode, forKey: .barcode)
        try c.encode(country, forKey: .country)
        try c.encode(edition, forKey: .edition)
        try c.encode(tracklist, forKey: .tracklist)
        try c.encode(coverCondition, forKey: .coverCondition)
        try c.encode(mediaCondition, forKey: .mediaCondition)
        try c.encode(status, forKey: .status)
        try c.encode(costPrice, forKey: .costPrice)
        try c.encode(salePrice, forKey: .salePrice)
        try c.encode(amountReceived, forKey: .amountReceived)
        try c.encodeIfPresent(consignedToId, forKey: .consignedToId)
        try c.encode(buyerName, forKey: .buyerName)
        try c.encode(notes, forKey: .notes)
        try c.encode(dateAdded, forKey: .dateAdded)
        try c.encodeIfPresent(dateSold, forKey: .dateSold)
        try c.encode(photos, forKey: .photos)
    }
}

class RecordStore: ObservableObject {
    @Published var records: [VinylRecord] = [] {
        didSet { saveRecords() }
    }
    @Published var consignees: [Consignee] = [] {
        didSet { saveConsignees() }
    }
    @Published var appMode: AppMode = .collector {
        didSet {
            UserDefaults.standard.set(appMode.rawValue, forKey: modeKey)
        }
    }
    @Published var geminiAPIKey: String = "" {
        didSet {
            UserDefaults.standard.set(geminiAPIKey, forKey: geminiKeyName)
        }
    }

    private let legacyRecordsKey = "midia_inteligente_records_v1"
    private let modeKey = "midia_inteligente_mode_v1"
    private let geminiKeyName = "midia_inteligente_gemini_api_key_v1"

    private var recordsFileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("records.json")
    }

    private var consigneesFileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("consignees.json")
    }

    init() {
        load()
    }

    func add(_ record: VinylRecord) {
        records.insert(record, at: 0)
    }

    func update(_ record: VinylRecord) {
        if let index = records.firstIndex(where: { $0.id == record.id }) {
            records[index] = record
        }
    }

    func delete(at offsets: IndexSet) {
        records.remove(atOffsets: offsets)
    }

    func addConsignee(_ consignee: Consignee) {
        consignees.append(consignee)
    }

    func deleteConsignee(at offsets: IndexSet) {
        consignees.remove(atOffsets: offsets)
    }

    func consigneeName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return consignees.first(where: { $0.id == id })?.tradeName
    }

    var totalInvested: Double {
        records.reduce(0) { $0 + $1.costPrice }
    }

    var totalSalesRevenue: Double {
        records.filter { $0.status == .sold }.reduce(0) { $0 + $1.salePrice }
    }

    var totalReceived: Double {
        records.filter { $0.status == .sold }.reduce(0) { $0 + ($1.amountReceived > 0 ? $1.amountReceived : $1.salePrice) }
    }

    var estimatedProfit: Double {
        records.filter { $0.status == .sold }.reduce(0) { $0 + (($1.amountReceived > 0 ? $1.amountReceived : $1.salePrice) - $1.costPrice) }
    }

    private func saveRecords() {
        guard let encoded = try? JSONEncoder().encode(records) else { return }
        try? encoded.write(to: recordsFileURL, options: .atomic)
    }

    private func saveConsignees() {
        guard let encoded = try? JSONEncoder().encode(consignees) else { return }
        try? encoded.write(to: consigneesFileURL, options: .atomic)
    }

    private func load() {
        if let savedMode = UserDefaults.standard.string(forKey: modeKey),
           let mode = AppMode(rawValue: savedMode) {
            self.appMode = mode
        }

        if let savedKey = UserDefaults.standard.string(forKey: geminiKeyName) {
            self.geminiAPIKey = savedKey
        }

        if let data = try? Data(contentsOf: recordsFileURL),
           let decoded = try? JSONDecoder().decode([VinylRecord].self, from: data) {
            self.records = decoded
        } else if let data = UserDefaults.standard.data(forKey: legacyRecordsKey),
                  let decoded = try? JSONDecoder().decode([VinylRecord].self, from: data) {
            self.records = decoded
            saveRecords()
            UserDefaults.standard.removeObject(forKey: legacyRecordsKey)
        }

        if let cData = try? Data(contentsOf: consigneesFileURL),
           let decodedC = try? JSONDecoder().decode([Consignee].self, from: cData) {
            self.consignees = decodedC
        }
    }
}

extension UIImage {
    func compressedForCatalog(maxDimension: CGFloat = 1200, quality: CGFloat = 0.55) -> Data? {
        let maxSide = max(size.width, size.height)
        let scale = maxSide > maxDimension ? (maxDimension / maxSide) : 1.0
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}
