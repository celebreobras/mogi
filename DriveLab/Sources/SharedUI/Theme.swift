import SwiftUI
import UIKit

/// Identidade visual do Drive Lab: fundo claro, azul profundo e detalhes em azul elétrico.
enum DL {
    static let deep = Color.dynamic(light: 0x0B2350, dark: 0xA9C3FF)
    static let deepFill = Color.dynamic(light: 0x0B2350, dark: 0x13233F)
    static let electric = Color(hex: 0x2F7BFF)
    static let canvas = Color.dynamic(light: 0xF4F5F7, dark: 0x0A0C10)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x14171E)
    static let hairline = Color.dynamic(light: 0xE2E5EB, dark: 0x252A34)
    static let positive = Color(hex: 0x1F9D6B)
    static let caution = Color(hex: 0xD9912B)
    static let negative = Color(hex: 0xE0484E)

    static let radius: CGFloat = 22
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

/// Rótulo de seção em caixa alta com espaçamento, inspirado em painéis automotivos.
struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .tracking(1.1)
            .foregroundStyle(.secondary)
    }
}

/// Indicador de estado: verde, âmbar, vermelho ou neutro.
struct StatusDot: View {
    let color: Color
    var body: some View {
        Circle().fill(color).frame(width: 7, height: 7)
            .overlay(Circle().stroke(color.opacity(0.25), lineWidth: 3))
    }
}

/// Superfície discreta com borda fina. Usada com moderação.
struct Surface<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DL.surface, in: RoundedRectangle(cornerRadius: DL.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: DL.radius, style: .continuous).stroke(DL.hairline, lineWidth: 0.5))
    }
}

/// Par rótulo/valor compacto.
struct Metric: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Eyebrow(label)
            Text(value).font(.callout.weight(.medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Date {
    var shortTime: String { formatted(date: .omitted, time: .shortened) }
    var relativeShort: String { formatted(.relative(presentation: .named, unitsStyle: .abbreviated)) }
}
