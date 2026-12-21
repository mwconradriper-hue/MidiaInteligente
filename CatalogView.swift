import SwiftUI

struct CatalogView: View {
    @EnvironmentObject var store: RecordStore
    @State private var searchText = ""
    @State private var selectedStatus: RecordStatus? = nil

    var filteredRecords: [VinylRecord] {
        store.records.filter { record in
            let matchesSearch = searchText.isEmpty ||
                record.title.localizedCaseInsensitiveContains(searchText) ||
                record.artist.localizedCaseInsensitiveContains(searchText) ||
                record.label.localizedCaseInsensitiveContains(searchText)
            let matchesStatus = selectedStatus == nil || record.status == selectedStatus
            return matchesSearch && matchesStatus
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(title: "Todos", isSelected: selectedStatus == nil) {
                            selectedStatus = nil
                        }
                        ForEach(RecordStatus.allCases) { status in
                            filterChip(title: status.rawValue, isSelected: selectedStatus == status) {
                                selectedStatus = status
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }

                if filteredRecords.isEmpty {
                    ContentUnavailableView(
                        "Nenhum disco encontrado",
                        systemImage: "record.circle",
                        description: Text("Toque na aba Novo para cadastrar o seu primeiro disco.")
                    )
                } else {
                    List {
                        ForEach(filteredRecords) { record in
                            RecordRowView(record: record, showSellerInfo: store.appMode == .seller)
                        }
                        .onDelete { offsets in
                            let idsToDelete = offsets.map { filteredRecords[$0].id }
                            store.records.removeAll { idsToDelete.contains($0.id) }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Discos")
            .searchable(text: $searchText, prompt: "Pesquisar artista, álbum ou selo")
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.15))
                .foregroundColor(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}

struct RecordRowView: View {
    let record: VinylRecord
    let showSellerInfo: Bool

    var body: some View {
        HStack(spacing: 12) {
            if let data = record.coverImageData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.secondary.opacity(0.15))
                        .frame(width: 56, height: 56)
                    Image(systemName: "record.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(record.title.isEmpty ? "Sem título" : record.title)
                    .font(.headline)
                    .lineLimit(1)
                Text(record.artist.isEmpty ? "Artista desconhecido" : record.artist)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(record.condition.rawValue)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Capsule())
                    if !record.year.isEmpty {
                        Text(record.year)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(record.status.rawValue)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(statusColor(record.status))
                if showSellerInfo && record.salePrice > 0 {
                    Text(record.salePrice, format: .currency(code: "BRL"))
                        .font(.subheadline.weight(.medium))
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func statusColor(_ status: RecordStatus) -> Color {
        switch status {
        case .available: return .green
        case .reserved: return .orange
        case .sold: return .secondary
        }
    }
}
