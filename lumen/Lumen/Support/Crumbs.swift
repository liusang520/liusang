import Foundation

/// 崩溃面包屑：每个关键步骤先写一行到 UserDefaults，成功后清掉。
/// 万一某步把 App 崩了，下次启动就能看到「上次崩在哪一步」——
/// 不用连电脑抓日志，截图给我就行。
enum Crumbs {

    private static let key = "lumen.crumb"

    static func mark(_ step: String) {
        UserDefaults.standard.set(step, forKey: key)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func last() -> String? {
        UserDefaults.standard.string(forKey: key)
    }
}
