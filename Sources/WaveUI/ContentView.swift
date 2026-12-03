import SwiftUI
import WaveKit

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localizer.self) private var l
    @State private var section: SidebarItem? = .installed
    @State private var selectedPackage: String?
    @State private var showingInstall = false
    @State private var installTarget = ""

    var body: some View {
        // The status bar is a row of the window, not a `safeAreaInset` overlay:
        // as an overlay it covered the bottom of the sidebar, hiding the
        // language picker that lives there.
        VStack(spacing: 0) {
            splitView
            Divider()
            StatusBar()
        }
        .task {
            await model.refresh(force: false)
        }
        .alert(l(.waveError), isPresented: errorIsPresented) {
            Button(l(.ok)) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var splitView: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                List(SidebarItem.allCases, selection: $section) { item in
                    HStack {
                        Label(l(item.titleKey), systemImage: item.systemImage)
                        if item == .upgrades, !model.outdated.isEmpty {
                            Spacer()
                            Text("\(model.outdated.count)")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(.orange.opacity(0.2), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                    }
                    .tag(item)
                }
                .listStyle(.sidebar)

                Divider()
                LanguagePicker()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } content: {
            switch section ?? .installed {
            case .installed:
                InstalledListView(selection: $selectedPackage)
            case .upgrades:
                UpgradesView()
            case .discover:
                DiscoverListView(selection: $selectedPackage)
            case .doctor:
                DoctorView()
            case .config:
                ConfigView()
            }
        } detail: {
            if let selectedPackage {
                PackageDetailView(packageName: selectedPackage)
                    .id(selectedPackage)
            } else {
                VStack(spacing: 10) {
                    AppIconView(size: 88)
                        .opacity(0.9)
                    Text(l(.selectPackage))
                        .font(.title3.weight(.semibold))
                    Text(l(.selectPackageDetail))
                        .font(.callout)
                        .foregroundStyle(Color.waveSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    installTarget = selectedPackage ?? ""
                    showingInstall = true
                } label: {
                    Label(l(.installEllipsis), systemImage: "plus")
                }
                .keyboardShortcut("i", modifiers: [.command])
                .help(l(.installHelp))
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label(l(.refresh), systemImage: "arrow.clockwise")
                }
                .disabled(model.isLoading)
                .help(l(.refreshHelp))
            }
        }
        .sheet(isPresented: $showingInstall) {
            InstallSheet(packageName: installTarget)
                .environment(model)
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
    @Environment(Localizer.self) private var l

    var body: some View {
        HStack(spacing: 12) {
            if model.isLoading {
                ProgressView().controlSize(.small)
            }
            Text(l(.installedCount, model.installed.count))
            Text("·")
            Text(l(.indexCount, model.catalog.count))
            Spacer()
            if let issue = model.compatibilityIssue {
                Label(compatibilityText(issue), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } else if let lastRefresh = model.lastRefresh {
                Text(l(.updated, lastRefresh.formatted(date: .omitted, time: .shortened)))
                    .foregroundStyle(Color.waveSecondary)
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

    private func compatibilityText(_ issue: AppModel.CompatibilityIssue) -> String {
        switch issue {
        case let .tooNew(protocolNumber, supported):
            l(.compatTooNew, protocolNumber, supported)
        case let .missingCapabilities(version, capabilities):
            l(.compatMissing, version, capabilities.joined(separator: ", "))
        }
    }
}


/// Sidebar language switch. The choice is remembered across launches.
private struct LanguagePicker: View {
    @Environment(Localizer.self) private var l

    var body: some View {
        @Bindable var localizer = l
        HStack(spacing: 6) {
            Image(systemName: "globe")
                .foregroundStyle(Color.waveSecondary)
                .font(.caption)
            Picker(l(.language), selection: $localizer.language) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
        }
    }
}
