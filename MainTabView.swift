import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var store: RecordStore

    var body: some View {
        TabView {
            CatalogView()
                .tabItem {
                    Label("Discos", systemImage: "record.circle")
                }

            AddRecordView()
                .tabItem {
                    Label("Novo", systemImage: "plus.circle.fill")
                }

            if store.appMode == .seller {
                SalesView()
                    .tabItem {
                        Label("Vendas", systemImage: "chart.bar.fill")
                    }
            }

            SettingsView()
                .tabItem {
                    Label("Ajustes", systemImage: "gearshape.fill")
                }
        }
    }
}
