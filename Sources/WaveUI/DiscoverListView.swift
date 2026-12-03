import SwiftUI

struct DiscoverListView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    let selection: Binding<String?>
    @State private var search = ""

    private var filtered: [String] {
        guard !search.isEmpty else { return model.catalog }
        return model.catalog.filter { $0.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        List(filtered, id: \.self, selection: selection) { name in
            PackageRow(name: name, detail: l(.inTheIndex))
                .tag(name)
        }
        .navigationTitle(l(.sectionDiscover))
        .searchable(text: $search, placement: .toolbar, prompt: l(.searchIndex))
        .overlay {
            if model.isLoading && model.catalog.isEmpty {
                ProgressView(l(.readingIndex))
            } else if filtered.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
    }
}
