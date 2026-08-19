import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ColumnStore
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.split.3x1").font(.title2)
                Text("XColumn Mac").font(.headline)
                Text("Prototype").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button { store.addColumn() } label: { Label("Add column", systemImage: "plus") }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                NSApp.keyWindow?.zoom(nil)
            }
            Divider()
            ScrollView(.horizontal) {
                LazyHStack(spacing: 1) {
                    ForEach(store.columns) { column in
                        ColumnView(column: column).frame(width: 390).environmentObject(store)
                        Divider()
                    }
                }
            }
        }
    }
}

private struct ColumnView: View {
    @EnvironmentObject private var store: ColumnStore
    @State private var draft: ColumnConfiguration
    @State private var reloadToken = UUID()
    @State private var showingSettings = false
    @State private var isDropTarget = false
    @State private var canGoBack = false
    @State private var backToken = UUID()
    @State private var homeToken = UUID()

    init(column: ColumnConfiguration) { _draft = State(initialValue: column) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.secondary)
                    .padding(4)
                    .contentShape(Rectangle())
                    .draggable(draft.id.uuidString)
                    .help("Drag to reorder this column")
                Button { backToken = UUID() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.plain)
                    .disabled(!canGoBack)
                    .help("Go back")
                Button { homeToken = UUID() } label: { Image(systemName: "house") }
                    .buttonStyle(.plain)
                    .help("Go to this column's start page")
                Text(draft.title).font(.subheadline.bold()).lineLimit(1)
                Spacer()
                if draft.autoRefresh {
                    Image(systemName: "arrow.clockwise").foregroundStyle(.green)
                        .help("Refreshes every \(Int(draft.refreshInterval)) seconds")
                }
                Button { reloadToken = UUID() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.plain).help("Refresh now")
                Button { showingSettings.toggle() } label: { Image(systemName: "gearshape") }
                    .buttonStyle(.plain).popover(isPresented: $showingSettings) { settings }
                Menu {
                    Button("Move left") { store.moveColumn(id: draft.id, by: -1) }
                    Button("Move right") { store.moveColumn(id: draft.id, by: 1) }
                    Divider()
                    Button("Remove column", role: .destructive) { store.removeColumn(id: draft.id) }
                } label: { Image(systemName: "ellipsis") }
                .menuStyle(.borderlessButton).frame(width: 20)
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .contentShape(Rectangle())
            .dropDestination(for: String.self) { items, _ in
                guard let value = items.first, let sourceID = UUID(uuidString: value) else { return false }
                store.moveColumn(id: sourceID, before: draft.id)
                return true
            } isTargeted: { targeted in
                isDropTarget = targeted
            }
            Divider()
            WebColumnView(urlString: draft.url, refreshInterval: draft.refreshInterval,
                          autoRefresh: draft.autoRefresh, reloadToken: reloadToken,
                          backToken: backToken, homeToken: homeToken,
                          homeURL: draft.homeURL ?? draft.url) { url, backAvailable in
                canGoBack = backAvailable
                if draft.url != url {
                    draft.url = url
                    store.updateCurrentURL(id: draft.id, url: url)
                }
            }
        }
        .overlay(alignment: .leading) {
            if isDropTarget {
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: 4)
                    .allowsHitTesting(false)
            }
        }
    }

    private var settings: some View {
        Form {
            TextField("Title", text: $draft.title)
            TextField("URL", text: $draft.url)
            Toggle("Auto refresh", isOn: $draft.autoRefresh)
            HStack {
                Text("Interval")
                Slider(value: $draft.refreshInterval, in: 15...300, step: 15)
                Text("\(Int(draft.refreshInterval))s").monospacedDigit()
            }
            Button("Apply") {
                draft.homeURL = draft.url
                store.update(draft); reloadToken = UUID(); showingSettings = false
            }
        }
        .padding().frame(width: 340)
    }
}
