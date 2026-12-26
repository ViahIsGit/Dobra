enum Accent: String, CaseIterable {
    case plum = "Ameixa"
    case sage = "Sálvia"
    case ocean = "Oceano"
}
enum Mode: String, CaseIterable {
    case system = "Sistema"
    case light = "Claro"
    case dark = "Escuro"
    case oled = "OLED"
}

struct Ink: Sendable {
    let p, onP, container, onContainer, second, third, bg, layer, text, muted, line, danger: Int
    init(_ mode: Mode, _ accent: Accent) {
        let dark = mode == .dark || mode == .oled
        switch (dark, accent) {
        case (false, .plum): (p, onP, container, onContainer) = (0x6737B8, 0xFFFFFF, 0xEADDFF, 0x361364)
        case (true, .plum): (p, onP, container, onContainer) = (0xD3B6FF, 0x2E0757, 0x493069, 0xF6EBFF)
        case (false, .sage): (p, onP, container, onContainer) = (0x22604A, 0xFFFFFF, 0xC6F1D9, 0x053C2D)
        case (true, .sage): (p, onP, container, onContainer) = (0x96D7B4, 0x082F25, 0x204B39, 0xCAFFDE)
        case (false, .ocean): (p, onP, container, onContainer) = (0x115793, 0xFFFFFF, 0xD0E7FF, 0x082D55)
        case (true, .ocean): (p, onP, container, onContainer) = (0xA1CEFF, 0x072644, 0x193F66, 0xE9F5FF)
        }
        switch mode {
        case .oled: (bg, layer, text, muted, line) = (0, 0x171518, 0xFFFFFF, 0xD1CAD9, 0xA098A9)
        case .dark: (bg, layer, text, muted, line) = (0x19161E, 0x292530, 0xF9F4FC, 0xC9C1D1, 0xA298AC)
        default: (bg, layer, text, muted, line) = (0xFFFAFF, 0xF2EDF6, 0x201B26, 0x5F576A, 0x797080)
        }
        (second, third, danger) = dark ? (0xACDEDA, 0xFFB68B, 0xFFB4AB) : (0x255E5A, 0x8F420F, 0xA62529)
    }
}
