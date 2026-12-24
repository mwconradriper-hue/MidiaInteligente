import SwiftUI

struct ConsigneesView: View {
    @EnvironmentObject var store: RecordStore
    @State private var showingAdd = false
    @State private var tradeName = ""
    @State private var phone = ""
    @State private var commissionText = ""
    @State private var notes = ""

    private func consignedCount(for consigneeId: UUID) -> Int {
        store.records.filter { $0.consignedToId == consigneeId && $0.status == .consigned }.count
    }

    private func soldCount(for consigneeId: UUID) -> Int {
        store.records.filter { $0.consignedToId == consigneeId && $0.status == .sold }.count
    }

    var body: some View {
        List {
            if store.consignees.isEmpty {
                ContentUnavailableView(
                    "Nenhum consignado",
                    systemImage: "storefront",
                    description: Text("Toque em + para cadastrar lojas ou parceiros.")
                )
            } else {
                ForEach(store.consignees) { c in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(c.tradeName)
                            .font(.headline)

                        HStack(spacing: 12) {
                            Label("Em posse: \(consignedCount(for: c.id))", systemImage: "opticaldisc")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.purple)

                            Label("Vendidos: \(soldCount(for: c.id))", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.green)
                        }

                        if !c.phone.isEmpty || c.commissionPercent > 0 {
                            HStack(spacing: 12) {
                                if !c.phone.isEmpty {
                                    Text(c.phone)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                if c.commissionPercent > 0 {
                                    Text("Comissão: \(Int(c.commissionPercent))%")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }

                        if !c.notes.isEmpty {
                            Text(c.notes)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onDelete(perform: store.deleteConsignee)
            }
        }
        .navigationTitle("Consignados")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAdd) {
            NavigationStack {
                Form {
                    Section("Dados básicos") {
                        TextField("Nome fantasia (obrigatório)", text: $tradeName)
                        TextField("Telefone / WhatsApp", text: $phone)
                            .keyboardType(.phonePad)
                        TextField("Comissão padrão (%)", text: $commissionText)
                            .keyboardType(.decimalPad)
                    }
                    Section("Observações") {
                        TextField("Endereço, combinado, contato...", text: $notes, axis: .vertical)
                            .lineLimit(2...4)
                    }
                }
                .navigationTitle("Novo consignado")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancelar") {
                            resetForm()
                            showingAdd = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Salvar") {
                            let pct = Double(commissionText.replacingOccurrences(of: ",", with: ".")) ?? 0
                            let item = Consignee(
                                tradeName: tradeName.trimmingCharacters(in: .whitespaces),
                                phone: phone.trimmingCharacters(in: .whitespaces),
                                commissionPercent: pct,
                                notes: notes.trimmingCharacters(in: .whitespaces)
                            )
                            store.addConsignee(item)
                            resetForm()
                            showingAdd = false
                        }
                        .disabled(tradeName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }

    private func resetForm() {
        tradeName = ""
        phone = ""
        commissionText = ""
        notes = ""
    }
}
