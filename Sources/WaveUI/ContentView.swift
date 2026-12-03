import SwiftUI
import WaveKit

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var section: SidebarItem? = .installed
    @State private var selectedPackage: String?

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $section) { item in
                Label(item.title, systemImage: item.systemImage)
                    .tag(item)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } content: {
            switch section ?? .installed {
            case .installed:
                InstalledListView(selection: $selectedPackage)
            case .discover:
                DiscoverListView(selection: $selectedPackage)
            }
        } detail: {
            if let selectedPackage {
                PackageDetailView(packageName: selectedPackage)
                    .id(selectedPackage)
            } else {
                ContentUnavailableView(
                    "Select a package",
                    systemImage: "shippingbox",
                    description: Text("Pick a package on the left to see its details."),
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(model.isLoading)
                .help("Reload the installed list and the package index")
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            StatusBar()
        }
        .task {
            await model.refresh(force: false)
        }
        .alert("wave error", isPresented: errorIsPresented) {
            Button("OK") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } },
        )
    }
}

private struct StatusBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            if model.isLoading {
                ProgressView().controlSize(.small)
            }
            Text("\(model.installed.count) installed")
            Text("·")
            Text("\(model.catalog.count) in the index")
            Spacer()
            if let lastRefresh = model.lastRefresh {
                Text("Updated \(lastRefresh.formatted(date: .omitted, time: .shortened))")
                    .foregroundStyle(.secondary)
            } else if let setupError = model.setupError {
                Text(setupError)
                    .foregroundStyle(.red)
            }
        }
        .font(.caption)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(.bar)
    }
}
