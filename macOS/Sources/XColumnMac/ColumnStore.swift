import Foundation

struct ColumnConfiguration: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var url: String
    var homeURL: String?
    var refreshInterval: TimeInterval = 60
    var autoRefresh = true
}

@MainActor
final class ColumnStore: ObservableObject {
    @Published var columns: [ColumnConfiguration] { didSet { save() } }
    private let defaultsKey = "xcolumn.mac.columns.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode([ColumnConfiguration].self, from: data),
           !decoded.isEmpty {
            columns = decoded.map { column in
                var migrated = column
                if migrated.homeURL == nil { migrated.homeURL = migrated.url }
                return migrated
            }
        } else {
            columns = [
                ColumnConfiguration(title: "Home", url: "https://x.com/home", homeURL: "https://x.com/home"),
                ColumnConfiguration(title: "Notifications", url: "https://x.com/notifications", homeURL: "https://x.com/notifications"),
                ColumnConfiguration(title: "Explore", url: "https://x.com/explore", homeURL: "https://x.com/explore")
            ]
        }
    }

    func addColumn() {
        columns.append(ColumnConfiguration(title: "New column", url: "https://x.com/home",
                                           homeURL: "https://x.com/home"))
    }
    func removeColumn(id: UUID) {
        guard columns.count > 1 else { return }
        columns.removeAll { $0.id == id }
    }
    func moveColumn(id: UUID, by offset: Int) {
        guard let current = columns.firstIndex(where: { $0.id == id }) else { return }
        let destination = current + offset
        guard columns.indices.contains(destination) else { return }
        columns.swapAt(current, destination)
    }
    func moveColumn(id: UUID, before targetID: UUID) {
        guard id != targetID,
              let source = columns.firstIndex(where: { $0.id == id }) else { return }
        let moved = columns.remove(at: source)
        guard let destination = columns.firstIndex(where: { $0.id == targetID }) else {
            columns.insert(moved, at: source)
            return
        }
        columns.insert(moved, at: destination)
    }
    func update(_ column: ColumnConfiguration) {
        guard let index = columns.firstIndex(where: { $0.id == column.id }) else { return }
        columns[index] = column
    }
    func updateCurrentURL(id: UUID, url: String) {
        guard let index = columns.firstIndex(where: { $0.id == id }),
              columns[index].url != url else { return }
        columns[index].url = url
    }
    private func save() {
        guard let data = try? JSONEncoder().encode(columns) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}
