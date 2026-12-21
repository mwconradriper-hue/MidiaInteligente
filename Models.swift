import Foundation
import SwiftUI

enum AppMode: String, Codable, CaseIterable, Identifiable {
    case collector = "Colecionador"
    case seller = "Vendedor"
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
    case sold = "Vendido"
    var id: String { rawValue }
}

struct VinylRecord: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var artist: String
    var year: String
    var label: String
    var genre: String
    var condition: RecordCondition = .veryGoodPlus
    var status: RecordStatus = .available
    var costPrice: Double = 0.0
    var salePrice: Double = 0.0
    var buyerName: String = ""
    var notes: String = ""
    var dateAdded: Date = Date()
    var dateSold: Date? = nil
    var coverImageData: Data? = nil
}

class RecordStore: ObservableObject {
    @Published var records: [VinylRecord] = [] {
        didSet { save() }
    }
    @Published var appMode: AppMode = .collector {
        didSet {
            UserDefaults.standard.set(appMode.rawValue, forKey: modeKey)
        }
    }

    private let recordsKey = "midia_inteligente_records_v1"
    private let modeKey = "midia_inteligente_mode_v1"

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

    var totalInvested: Double {
        records.reduce(0) { $0 + $1.costPrice }
    }

    var totalSalesRevenue: Double {
        records.filter { $0.status == .sold }.reduce(0) { $0 + $1.salePrice }
    }

    var estimatedProfit: Double {
        records.filter { $0.status == .sold }.reduce(0) { $0 + ($1.salePrice - $1.costPrice) }
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(encoded, forKey: recordsKey)
        }
    }

    private func load() {
        if let savedMode = UserDefaults.standard.string(forKey: modeKey),
           let mode = AppMode(rawValue: savedMode) {
            self.appMode = mode
        }
        if let data = UserDefaults.standard.data(forKey: recordsKey),
           let decoded = try? JSONDecoder().decode([VinylRecord].self, from: data) {
            self.records = decoded
        }
    }
}
