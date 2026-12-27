import Foundation

struct Account: Identifiable, Codable, Equatable, Hashable {
    let id: UUID          // 同时作为 WKWebsiteDataStore 的隔离标识
    let seq: Int          // 单调递增，删除不复用（同安卓版）
    var name: String
    var createdAt: Date
}

@MainActor
final class AccountStore: ObservableObject {
    static let maxAccounts = 10
    @Published private(set) var accounts: [Account] = []
    private var nextSeq: Int = 1
    private let defaults = UserDefaults.standard
    private let accountsKey = "accounts.v1"
    private let seqKey = "nextSeq.v1"

    init() {
        if let data = defaults.data(forKey: accountsKey),
           let list = try? JSONDecoder().decode([Account].self, from: data) {
            accounts = list.sorted { $0.seq < $1.seq }
        }
        nextSeq = max(defaults.integer(forKey: seqKey), (accounts.map(\.seq).max() ?? 0) + 1)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(accounts) {
            defaults.set(data, forKey: accountsKey)
        }
        defaults.set(nextSeq, forKey: seqKey)
    }

    @discardableResult
    func addAccount() -> Account? {
        guard accounts.count < Self.maxAccounts else { return nil }
        let account = Account(id: UUID(), seq: nextSeq, name: "账号 \(nextSeq)", createdAt: Date())
        nextSeq += 1
        accounts.append(account)
        persist()
        return account
    }

    func rename(_ account: Account, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        accounts[idx].name = trimmed
        persist()
    }

    func remove(_ account: Account) {
        accounts.removeAll { $0.id == account.id }
        persist()
    }
}
