enum ProgramName {
    static func friendly(_ program: String) -> String {
        switch program {
        case "claude": "Claude"
        case "zsh", "bash", "fish", "sh", "login": "terminal"
        default: program
        }
    }
}
