import SwiftUI

struct SalesView: View {
    @EnvironmentObject var store: RecordStore

    var soldRecords: [VinylRecord] {
        store.records.filter { $0.status == .sold }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Resumo") {
                    LabeledContent("Total investido") {
                        Text(store.totalInvested, format: .currency(code: "BRL"))
                    }
                    LabeledContent("Receita em vendas") {
                        Text(store.totalSalesRevenue, format: .currency(code: "BRL"))
                    }
                    LabeledContent("Lucro (vendidos)") {
                        Text(store.estimatedProfit, format: .currency(code: "BRL"))
                            .foregroundColor(store.estimatedProfit >= 0 ? .green : .red)
                            .fontWeight(.semibold)
                    }
                }

                Section("Discos vendidos (\(soldRecords.count))") {
                    if soldRecords.isEmpty {
                        Text("Ainda não há vendas registadas.")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(soldRecords) { record in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(record.artist) — \(record.title)")
                                    .font(.headline)
                                HStack {
                                    Text("Venda: \(record.salePrice, format: .currency(code: "BRL"))")
                                    Spacer()
                                    if !record.buyerName.isEmpty {
                                        Text(record.buyerName)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .font(.subheadline)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("Vendas")
        }
    }
}
