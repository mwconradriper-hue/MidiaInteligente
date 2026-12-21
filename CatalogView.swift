import SwiftUI
import PhotosUI

struct CatalogView: View {
    @EnvironmentObject var store: RecordStore
    @State private var searchText = ""
    @State private var selectedStatus: RecordStatus? = nil

    var filteredRecords: [VinylRecord] {
        store.records.filter { record in
            let matchesSearch = searchText.isEmpty ||
                record.title.localizedCaseInsensitiveContains(searchText) ||
                record.artist.localizedCaseInsensitiveContains(searchText) ||
                record.label.localizedCaseInsensitiveContains(searchText) ||
                record.catalogNumber.localizedCaseInsensitiveContains(searchText) ||
                record.barcode.localizedCaseInsensitiveContains(searchText)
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
                            NavigationLink(destination: RecordDetailView(record: record)) {
                                RecordRowView(record: record, showSellerInfo: store.appMode == .seller)
                            }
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
            .searchable(text: $searchText, prompt: "Artista, álbum, selo, cat# ou código")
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
            if let data = record.primaryImageData, let uiImage = UIImage(data: data) {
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
                    Text(record.format.rawValue)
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
                    if record.photos.count > 1 {
                        Text("\(record.photos.count) fotos")
                            .font(.caption2)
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

struct RecordDetailView: View {
    @EnvironmentObject var store: RecordStore
    @Environment(\.dismiss) private var dismiss
    @State var record: VinylRecord
    @State private var selectedTag: PhotoTag = .detail
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        Form {
            Section("Galeria de fotos (\(record.photos.count))") {
                if !record.photos.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(record.photos) { photo in
                                VStack(spacing: 4) {
                                    if let uiImage = UIImage(data: photo.imageData) {
                                        Image(uiImage: uiImage)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 140, height: 140)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    Text(photo.tag.rawValue)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Picker("Nova foto como", selection: $selectedTag) {
                    ForEach(PhotoTag.allCases) { tag in
                        Text(tag.rawValue).tag(tag)
                    }
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Adicionar foto", systemImage: "plus.circle")
                }
            }

            Section("Identificação") {
                TextField("Artista / Banda", text: $record.artist)
                TextField("Título do álbum", text: $record.title)
                Picker("Formato", selection: $record.format) {
                    ForEach(MediaFormat.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                TextField("Ano", text: $record.year)
                TextField("Género", text: $record.genre)
            }

            Section("Prensagem e catálogo") {
                TextField("Selo / Gravadora", text: $record.label)
                TextField("Nº de catálogo (Cat#)", text: $record.catalogNumber)
                TextField("Código de barras", text: $record.barcode)
                TextField("País de origem", text: $record.country)
                TextField("Edição", text: $record.edition)
            }

            Section("Estado") {
                Picker("Capa", selection: $record.coverCondition) {
                    ForEach(RecordCondition.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                Picker("Mídia", selection: $record.mediaCondition) {
                    ForEach(RecordCondition.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                Picker("Status", selection: $record.status) {
                    ForEach(RecordStatus.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
            }

            if store.appMode == .seller {
                Section("Valores e venda") {
                    TextField("Custo", value: $record.costPrice, format: .number)
                        .keyboardType(.decimalPad)
                    TextField("Venda", value: $record.salePrice, format: .number)
                        .keyboardType(.decimalPad)
                    TextField("Comprador", text: $record.buyerName)
                }
            }

            Section("Faixas (Tracklist)") {
                TextField("Lista de músicas...", text: $record.tracklist, axis: .vertical)
                    .lineLimit(3...10)
            }

            Section("Observações") {
                TextField("Detalhes, créditos, observações...", text: $record.notes, axis: .vertical)
                    .lineLimit(3...8)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(record.title.isEmpty ? "Detalhes" : record.title)
        .onChange(of: pickerItem) { _, newItem in
            Task {
                guard let newItem,
                      let data = try? await newItem.loadTransferable(type: Data.self),
                      let uiImage = UIImage(data: data),
                      let compressed = uiImage.compressedForCatalog() else { return }
                await MainActor.run {
                    record.photos.append(RecordPhoto(tag: selectedTag, imageData: compressed))
                    pickerItem = nil
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .font(.body.weight(.semibold))
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Guardar") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    if record.status == .sold && record.dateSold == nil {
                        record.dateSold = Date()
                    }
                    store.update(record)
                    dismiss()
                }
            }
        }
    }
}
