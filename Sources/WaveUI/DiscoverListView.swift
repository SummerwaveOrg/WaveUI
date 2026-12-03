import SwiftUI

struct DiscoverListView: View {
    @Environment(AppModel.self) private var model
    let selection: Binding<String?>
    @State private var search = ""

    private var filtered: [String] {
        guard !search.isEmpty else { return model.catalog }
        return model.catalog.filter { $0.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        List(filtered, id: \.self, selection: selection) { name in
            PackageRow(name: name, detail: "In the index")
                .tag(name)
        }
        .navigationTitle("Discover")
        .searchable(text: $search, placement: .toolbar, prompt: "Search the package index")
        .overlay {
            if model.isLoading && model.catalog.isEmpty {
                ProgressView("Reading the package index…")
            } else if filtered.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
    }
}
