import Darwin
import Foundation

/// What a server is, from the command it was started with. The command itself never leaves this file: it can hold a password.
enum ServerKind {
    private static let tools: [String: String] = [
        "next": "Next.js", "next-server": "Next.js", "nuxt": "Nuxt", "nuxi": "Nuxt", "@nuxt": "Nuxt", "vite": "Vite", "astro": "Astro", "webpack": "Webpack",
        "webpack-dev-server": "Webpack", "react-scripts": "Create React App", "ng": "Angular", "@angular": "Angular", "storybook": "Storybook", "expo": "Expo",
        "gatsby": "Gatsby", "wrangler": "Wrangler", "http-server": "http-server", "json-server": "json-server", "http.server": "Python http.server",
        "uvicorn": "Uvicorn", "gunicorn": "Gunicorn", "flask": "Flask", "manage.py": "Django", "jupyter-lab": "Jupyter", "jupyter-notebook": "Jupyter",
        "puma": "Rails", "rails": "Rails", "artisan": "Laravel", "ngrok": "ngrok", "cloudflared": "cloudflared",
        "postgres": "PostgreSQL", "mysqld": "MySQL", "redis-server": "Redis", "mongod": "MongoDB",
    ]

    static func name(of pid: pid_t) -> String? { name(for: arguments(of: pid)) }

    static func name(for arguments: [String]) -> String? {
        guard let program = arguments.first else { return nil }
        if program.contains("/go-build") { return "Go" }
        // Some write their name over the command, such as "next-server (v16)".
        if let known = tool(program.split(separator: " (").first.map(String.init) ?? program) { return known }
        // Then the script or module it runs. What comes after that belongs to the user.
        let rest = arguments.dropFirst()
        if let module = rest.firstIndex(of: "-m"), module + 1 < arguments.endIndex, !rest[..<module].contains(where: { !$0.hasPrefix("-") }) { return tool(arguments[module + 1]) }
        return rest.first { !$0.hasPrefix("-") }.flatMap(tool)
    }

    private static func tool(_ path: String) -> String? {
        let parts = path.split(separator: "/").map(String.init)
        if let last = parts.last, let known = tools[last] ?? tools[last.replacingOccurrences(of: ".js", with: "")] { return known }
        // node_modules/vite/bin/vite.js: the package says it, the innermost one.
        guard let modules = parts.lastIndex(of: "node_modules"), modules + 1 < parts.count else { return nil }
        return tools[parts[modules + 1]]
    }

    private static func arguments(of pid: pid_t) -> [String] {
        var query = [CTL_KERN, KERN_PROCARGS2, pid], size = 0
        guard sysctl(&query, 3, nil, &size, nil, 0) == 0, size > 4 else { return [] }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctl(&query, 3, &bytes, &size, nil, 0) == 0, size > 4 else { return [] }
        return arguments(in: bytes.prefix(size))
    }

    /// The number of arguments, the program's path, filling, and the arguments. The environment comes after them and is not read.
    static func arguments(in bytes: ArraySlice<UInt8>) -> [String] {
        guard bytes.count > 4 else { return [] }
        let count = bytes.prefix(4).reversed().reduce(0) { $0 << 8 | Int($1) }
        var rest = bytes.dropFirst(4).drop { $0 != 0 }.drop { $0 == 0 }
        var found: [String] = []
        // The first few say what it is.
        while found.count < min(count, 8), !rest.isEmpty {
            let word = rest.prefix { $0 != 0 }
            found.append(String(decoding: word, as: UTF8.self))
            rest = rest.dropFirst(word.count + 1)
        }
        return found
    }
}
