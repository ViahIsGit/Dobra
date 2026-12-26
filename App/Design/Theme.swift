import SwiftUI
import UIKit

extension Color {
    init(rgb: Int) {
        self.init(
            .sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255)
    }
}
struct Theme: Sendable, Equatable {
    let primary, onPrimary, primaryContainer, onPrimaryContainer, secondary, tertiary, surface,
        surfaceContainer, onSurface, onSurfaceVariant, outline, error: Color
    var compact = false
    var haptics = true
    var reduce = false
    var high = false
    var motion: Animation? { reduce ? nil : .easeOut(duration: 0.16) }
    init(_ mode: Mode = .light, accent: Accent = .plum, high: Bool = false) {
        let i = Ink(mode, accent)
        primary = Color(rgb: i.p)
        onPrimary = Color(rgb: i.onP)
        primaryContainer = Color(rgb: i.container)
        onPrimaryContainer = Color(rgb: i.onContainer)
        surface = Color(rgb: i.bg)
        surfaceContainer = Color(rgb: i.layer)
        onSurface = Color(rgb: i.text)
        onSurfaceVariant = Color(rgb: high ? i.text : i.muted)
        outline = Color(rgb: high ? i.text : i.line)
        error = Color(rgb: i.danger)
        secondary = Color(rgb: i.second)
        tertiary = Color(rgb: i.third)
        self.high = high
    }
    @MainActor func tap() {
        if haptics { UISelectionFeedbackGenerator().selectionChanged() }
    }
}

extension EnvironmentValues {
    @Entry var theme = Theme()
}

struct Themed: ViewModifier {
    @AppStorage("mode") var mode = Mode.system
    @AppStorage("accent") var accent = Accent.plum
    @AppStorage("compact") var compact = false
    @AppStorage("haptics") var haptics = true
    @Environment(\.colorScheme) var scheme
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.accessibilityReduceMotion) var reduce
    func body(content: Content) -> some View {
        let selected: Mode = mode == .system ? (scheme == .dark ? .dark : .light) : mode
        let theme: Theme = {
            var t = Theme(selected, accent: accent, high: contrast == .increased)
            t.haptics = haptics
            t.compact = compact
            t.reduce = reduce
            return t
        }()
        content.environment(\.theme, theme)
            .tint(theme.primary).foregroundStyle(theme.onSurface)
            .preferredColorScheme(mode == .system ? nil : mode == .light ? .light : .dark)
            .environment(\.locale, Locale(identifier: "pt_BR"))
    }
}

struct Paper: Shape {
    var face = false
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let cut = min(22, min(w, h) * 0.31)
        let r = cut * 0.8
        var p = Path()
        p.move(to: CGPoint(x: w - cut, y: 0))
        p.addLine(to: CGPoint(x: w, y: cut))
        if face {
            p.addLine(to: CGPoint(x: w - cut * 0.6, y: cut))
            p.addQuadCurve(to: CGPoint(x: w - cut, y: cut * 0.6), control: CGPoint(x: w - cut, y: cut))
        } else {
            p.addLine(to: CGPoint(x: w, y: h - r))
            p.addQuadCurve(to: CGPoint(x: w - r, y: h), control: CGPoint(x: w, y: h))
            p.addLine(to: CGPoint(x: r, y: h))
            p.addQuadCurve(to: CGPoint(x: 0, y: h - r), control: CGPoint(x: 0, y: h))
            p.addLine(to: CGPoint(x: 0, y: r))
            p.addQuadCurve(to: CGPoint(x: r, y: 0), control: .zero)
        }
        p.closeSubpath()
        return p
    }
}
struct Fold: View {
    @Environment(\.theme) var t
    var body: some View {
        ZStack {
            Paper().fill(t.primary)
            Paper(face: true).fill(t.primaryContainer)
        }.accessibilityHidden(true)
    }
}
struct Mark: View {
    @Environment(\.theme) var t
    var body: some View {
        ZStack {
            Paper().fill(t.tertiary).rotationEffect(.degrees(-11)).offset(x: -7, y: 7)
            Fold().overlay {
                Image(systemName: "ellipsis.bubble.fill").resizable().scaledToFit().padding(14).foregroundStyle(
                    t.onPrimary)
            }.offset(x: 5, y: -5)
        }.frame(width: 64, height: 64).accessibilityHidden(true)
    }
}

struct Connected: View {
    @Environment(\.theme) var t
    @Environment(\.dynamicTypeSize) var size
    let options: [(String, String)]
    @Binding var selection: String
    var body: some View {
        let layout =
            size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            ForEach(options.indices, id: \.self) { i in
                let item = options[i]
                let chosen = item.0 == selection
                let left: CGFloat = i == 0 || chosen ? 24 : 6
                let right: CGFloat = i == options.count - 1 || chosen ? 24 : 6
                Button {
                    withAnimation(t.reduce ? nil : .spring(duration: 0.28, bounce: 0.12)) { selection = item.0 }
                    t.tap()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: item.1)
                        if chosen || size.isAccessibilitySize { Text(item.0).font(.subheadline.bold()) }
                    }.padding(.horizontal, 12).padding(.vertical, 8)
                        .frame(
                            minWidth: 44, maxWidth: chosen || size.isAccessibilitySize ? .infinity : nil,
                            minHeight: 48
                        )
                        .foregroundStyle(chosen ? t.onPrimary : t.onSurface)
                        .background(
                            chosen ? t.primary : t.surfaceContainer,
                            in: UnevenRoundedRectangle(
                                topLeadingRadius: left, bottomLeadingRadius: left, bottomTrailingRadius: right,
                                topTrailingRadius: right)
                        )
                        .contentShape(Rectangle())
                }.accessibilityLabel(item.0).accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }.buttonStyle(.plain)
    }
}

struct Avatar: View {
    let name: String
    var body: some View {
        let palette = [0x5F3098, 0x995024, 0x206658, 0x305D95]
        let color = palette[name.utf8.reduce(0) { $0 + Int($1) } % 4]
        ZStack {
            Circle().fill(Color(rgb: color))
            Circle().fill(.white.opacity(0.18)).offset(x: 9, y: 10)
            Text(String(name.prefix(1))).font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
        }.frame(width: 36, height: 36).clipShape(Circle()).accessibilityHidden(true)
    }
}

struct SolidButton: ButtonStyle {
    @Environment(\.theme) var t
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(enabled ? t.onPrimary : t.onSurfaceVariant)
            .background(
                enabled ? t.primary : t.surfaceContainer,
                in: RoundedRectangle(cornerRadius: configuration.isPressed ? 12 : 24))
    }
}
