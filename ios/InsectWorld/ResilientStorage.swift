import Foundation

/// 读本地存储时的两道保险，供笔记、照片、学习进度、问答历史共用。
///
/// 原先各个存储都是 `try? JSONDecoder().decode(整个集合)`：只要有一条记录解不开（字段改名、
/// 写入时被打断），整份数据就当作空的，下一次保存再把空集合写回去 —— 所有笔记一起没了。
///
/// 1. 逐条解码：坏的那条丢掉，其余照常读出。
/// 2. 只要有任何一条没读出来（或整份都读不出来），先把原始字节另存一份
///    `<key>.unreadable`，再允许覆盖。将来改结构时还有机会把数据捞回来。
enum ResilientStorage {
    /// 解不开时值为 nil，而不是让整个集合解码失败
    private struct Lossy<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: Decoder) throws {
            value = try? Value(from: decoder)
        }
    }

    static func backupKey(for key: String) -> String { key + ".unreadable" }

    static func loadArray<Element: Decodable>(_ type: Element.Type, key: String, defaults: UserDefaults) -> [Element] {
        guard let data = defaults.data(forKey: key) else { return [] }
        guard let rows = try? JSONDecoder().decode([Lossy<Element>].self, from: data) else {
            preserve(data, key: key, defaults: defaults)
            return []
        }
        let values = rows.compactMap(\.value)
        if values.count != rows.count { preserve(data, key: key, defaults: defaults) }
        return values
    }

    static func loadDictionary<Value: Decodable>(_ type: Value.Type, key: String, defaults: UserDefaults) -> [String: Value] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        guard let rows = try? JSONDecoder().decode([String: Lossy<Value>].self, from: data) else {
            preserve(data, key: key, defaults: defaults)
            return [:]
        }
        let values = rows.compactMapValues(\.value)
        if values.count != rows.count { preserve(data, key: key, defaults: defaults) }
        return values
    }

    /// 只保留第一次读坏时的原始数据：之后的覆盖写入都已经是丢过记录的版本了
    private static func preserve(_ data: Data, key: String, defaults: UserDefaults) {
        let backup = backupKey(for: key)
        guard defaults.data(forKey: backup) == nil else { return }
        defaults.set(data, forKey: backup)
    }
}
