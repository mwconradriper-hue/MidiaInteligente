import SwiftUI
import PhotosUI

struct CatalogView: View {
    @EnvironmentObject var store: RecordStore
    @State private var searchText = ""
    @State private var selectedStatus: RecordStatus? = nil
    @State private var onlyWithoutPhoto = false
    @State private var recordToSell: VinylRecord? = nil

    private var normalizedQuery: String {
        searchText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    private func matches(_ text: String, query: String) -> Bool {
        text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .contains(query)
    }

    private var withoutPhotoCount: Int {
        store.records.filter { $0.photos.isEmpty }.count
    }

    private func count(for status: RecordStatus) -> Int {
        store.records.filter { $0.status == status }.count
    }

    var filteredRecords: [VinylRecord] {
        let query = normalizedQuery
        return store.records.filter { record in
            let matchesSearch = query.isEmpty ||
                matches(record.title, query: query) ||
                matches(record.artist, query: query) ||
                matches(record.year, query: query) ||
                matches(record.label, query: query) ||
                matches(record.catalogNumber, query: query) ||
                matches(record.barcode, query: query) ||
                (store.consigneeName(for: record.consignedToId).map { matches($0, query: query) } ?? false)
            let matchesStatus = selectedStatus == nil || record.status == selectedStatus
            let matchesPhoto = !onlyWithoutPhoto || record.photos.isEmpty
            return matchesSearch && matchesStatus && matchesPhoto
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(
                            title: "Todos (\(store.records.count))",
                            isSelected: selectedStatus == nil && !onlyWithoutPhoto
                        ) {
                            selectedStatus = nil
                            onlyWithoutPhoto = false
                        }

                        filterChip(
                            title: "Sem foto (\(withoutPhotoCount))",
                            isSelected: onlyWithoutPhoto,
                            tint: .orange
                        ) {
                            onlyWithoutPhoto.toggle()
                        }

                        ForEach(RecordStatus.allCases) { status in
                            filterChip(
                                title: "\(status.rawValue) (\(count(for: status)))",
                                isSelected: selectedStatus == status
                            ) {
                                if selectedStatus == status {
                                    selectedStatus = nil
                                } else {
                                    selectedStatus = status
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }

                if filteredRecords.isEmpty {
                    ContentUnavailableView(
                        onlyWithoutPhoto ? "Todos com capa!" : "Nenhum disco encontrado",
                        systemImage: onlyWithoutPhoto ? "checkmark.circle" : "record.circle",
                        description: Text(
                            onlyWithoutPhoto
                                ? "Não há nenhum disco sem foto neste filtro."
                                : (searchText.isEmpty
                                    ? "Toque na aba Novo para cadastrar o seu primeiro disco."
                                    : "Nenhum resultado para \"\(searchText)\".")
                        )
                    )
                } else {
                    List {
                        ForEach(filteredRecords) { record in
                            NavigationLink(destination: RecordDetailView(record: record)) {
                                RecordRowView(
                                    record: record,
                                    consignees: store.consignees,
                                    consigneeName: store.consigneeName(for: record.consignedToId),
                                    showSellerInfo: true,
                                    onChangeStatus: { newStatus, consigneeId in
                                        var updated = record
                                        if newStatus == .sold {
                                            recordToSell = record
                                        } else {
                                            updated.status = newStatus
                                            updated.consignedToId = (newStatus == .consigned) ? consigneeId : nil
                                            store.update(updated)
                                        }
                                    }
                                )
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
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Buscar título, artista, ano, cat# ou consignado"
            )
            .sheet(item: $recordToSell) { record in
                MarkAsSoldSheet(record: record) { totalSale, received, date in
                    var updated = record
                    updated.status = .sold
                    updated.salePrice = totalSale
                    updated.amountReceived = received
                    updated.dateSold = date
                    store.update(updated)
                }
            }
        }
    }

    private func filterChip(title: String, isSelected: Bool, tint: Color = .accentColor, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? tint : Color.secondary.opacity(0.15))
                .foregroundColor(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}

struct RecordRowView: View {
    let record: VinylRecord
    let consignees: [Consignee]
    let consigneeName: String?
    let showSellerInfo: Bool
    let onChangeStatus: (RecordStatus, UUID?) -> Void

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
                    if !record.catalogNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(record.catalogNumber)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.15))
                            .foregroundColor(.blue)
                            .clipShape(Capsule())
                    }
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
                if record.status == .consigned, let name = consigneeName {
                    Text("Consignado: \(name)")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.purple)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Menu {
                    Button {
                        onChangeStatus(.available, nil)
                    } label: {
                        Label("Disponível", systemImage: "checkmark.circle")
                    }

                    Button {
                        onChangeStatus(.reserved, nil)
                    } label: {
                        Label("Reservado", systemImage: "clock")
                    }

                    Menu {
                        if consignees.isEmpty {
                            Text("Cadastre consignados em Ajustes")
                        } else {
                            ForEach(consignees) { c in
                                Button(c.tradeName) {
                                    onChangeStatus(.consigned, c.id)
                                }
                            }
                        }
                    } label: {
                        Label("Consignado para...", systemImage: "storefront")
                    }

                    Divider()

                    Button {
                        onChangeStatus(.sold, nil)
                    } label: {
                        Label("Vendido...", systemImage: "dollarsign.circle")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(record.status.rawValue)
                            .font(.caption.weight(.semibold))
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(statusColor(record.status).opacity(0.15))
                    .foregroundColor(statusColor(record.status))
                    .clipShape(Capsule())
                }
                .buttonStyle(.borderless)

                if showSellerInfo && record.salePrice > 0 {
                    Text(record.salePrice, format: .currency(code: "BRL"))
                        .font(.caption.weight(.medium))
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func statusColor(_ status: RecordStatus) -> Color {
        switch status {
        case .available: return .green
        case .reserved: return .orange
        case .consigned: return .purple
        case .sold: return .secondary
        }
    }
}

struct MarkAsSoldSheet: View {
    let record: VinylRecord
    let onSave: (Double, Double, Date) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var totalSaleText = ""
    @State private var receivedText = ""
    @State private var saleDate = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section("Disco") {
                    Text(record.title.isEmpty ? "Sem título" : record.title)
                        .font(.headline)
                    if !record.artist.isEmpty {
                        Text(record.artist)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Dados da venda") {
                    TextField("Valor total da venda (R$)", text: $totalSaleText)
                        .keyboardType(.decimalPad)
                    TextField("Valor recebido (R$)", text: $receivedText)
                        .keyboardType(.decimalPad)
                    DatePicker("Data da venda", selection: $saleDate, displayedComponents: .date)
                }
            }
            .navigationTitle("Registrar venda")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if record.salePrice > 0 {
                    totalSaleText = String(format: "%.2f", record.salePrice)
                }
                if record.amountReceived > 0 {
                    receivedText = String(format: "%.2f", record.amountReceived)
                }
                if let existingDate = record.dateSold {
                    saleDate = existingDate
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Confirmar") {
                        let total = Double(totalSaleText.replacingOccurrences(of: ",", with: ".")) ?? 0
                        let received = Double(receivedText.replacingOccurrences(of: ",", with: ".")) ?? total
                        onSave(total, received, saleDate)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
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
                                    ZStack(alignment: .topTrailing) {
                                        if let uiImage = UIImage(data: photo.imageData) {
                                            Image(uiImage: uiImage)
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 140, height: 140)
                                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                        }

                                        Button {
                                            record.photos.removeAll { $0.id == photo.id }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.title3)
                                                .symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .red)
                                                .padding(6)
                                        }
                                        .buttonStyle(.borderless)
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

            Section("Estado e destino") {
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

                if record.status == .consigned {
                    Picker("Consignado", selection: $record.consignedToId) {
                        Text("Selecionar...").tag(UUID?.none)
                        ForEach(store.consignees) { c in
                            Text(c.tradeName).tag(UUID?.some(c.id))
                        }
                    }
                }
            }

            Section("Valores e venda") {
                TextField("Custo (R$)", value: $record.costPrice, format: .number)
                    .keyboardType(.decimalPad)
                TextField("Valor total da venda (R$)", value: $record.salePrice, format: .number)
                    .keyboardType(.decimalPad)
                TextField("Valor recebido (R$)", value: $record.amountReceived, format: .number)
                    .keyboardType(.decimalPad)
                if record.status == .sold {
                    DatePicker(
                        "Data da venda",
                        selection: Binding(
                            get: { record.dateSold ?? Date() },
                            set: { record.dateSold = $0 }
                        ),
                        displayedComponents: .date
                    )
                }
                TextField("Comprador", text: $record.buyerName)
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
