import Foundation

/// Roteiro de testes no veículo, com resultado anotado pelo usuário.
public struct CompatTest: Identifiable, Hashable, Sendable {
    public let id: String
    public let area: String
    public let title: String
    public let how: String
}

public enum CompatResult: String, Codable, CaseIterable, Sendable {
    case pending, pass, partial, fail, unavailable

    public var title: String {
        switch self {
        case .pending: "Pendente"
        case .pass: "Funciona"
        case .partial: "Parcial"
        case .fail: "Não funciona"
        case .unavailable: "Não se aplica"
        }
    }
}

public struct CompatEntry: Codable, Hashable, Sendable {
    public var result: CompatResult
    public var note: String
    public var date: Date

    public init(result: CompatResult, note: String = "", date: Date = Date()) {
        self.result = result
        self.note = note
        self.date = date
    }
}

public struct Compatibility: Sendable {
    public static let catalog: [CompatTest] = [
        CompatTest(id: "w.gallery", area: "Widgets", title: "Widgets aparecem na lista do CarPlay",
                   how: "Ajustes → Geral → CarPlay → veículo → Widgets. Procure os cinco widgets do Drive Lab."),
        CompatTest(id: "w.display", area: "Widgets", title: "Widgets exibidos na central",
                   how: "Na central, deslize até a área de widgets. Anote se aparecem esmaecidos."),
        CompatTest(id: "w.probe.tap", area: "Widgets", title: "Toque no widget Diagnóstico",
                   how: "Toque em Testar. O contador deve subir e mostrar o horário do toque."),
        CompatTest(id: "w.weather.switch", area: "Widgets", title: "Alternar cidade no widget Clima",
                   how: "Toque em Alternar. A cidade muda e a temperatura é atualizada."),
        CompatTest(id: "w.parking", area: "Widgets", title: "Iniciar e encerrar estacionamento",
                   how: "Toque em Iniciar, aguarde 1 minuto e toque em Encerrar."),
        CompatTest(id: "w.command", area: "Widgets", title: "Comando HTTP pelo widget",
                   how: "Toque no botão do widget Comando. Confira o status HTTP exibido."),
        CompatTest(id: "w.locked", area: "Widgets", title: "Widgets com iPhone bloqueado",
                   how: "Repita os toques com o iPhone bloqueado."),
        CompatTest(id: "w.refresh", area: "Widgets", title: "Atualização automática",
                   how: "Deixe a central ligada por 30 minutos e veja se o horário do clima mudou."),
        CompatTest(id: "la.parking", area: "Live Activity", title: "Atividade de estacionamento no CarPlay",
                   how: "Inicie o estacionamento pelo app. Veja se o cronômetro aparece no Dashboard da central."),
        CompatTest(id: "m.audio", area: "Mídia", title: "Áudio pelo sistema do carro",
                   how: "Reproduza o clipe de teste e confirme o som nos alto-falantes."),
        CompatTest(id: "m.nowplaying", area: "Mídia", title: "Informações em Reproduzindo",
                   how: "Com áudio tocando, abra Reproduzindo na central e veja título e controles."),
        CompatTest(id: "m.airplay", area: "Mídia", title: "Destino AirPlay de vídeo do carro",
                   how: "Abra o seletor AirPlay. Anote se a central aparece como destino de vídeo."),
        CompatTest(id: "m.video", area: "Mídia", title: "Vídeo na central com o carro parado",
                   how: "Escolha a central no AirPlay. Anote vídeo, só áudio ou erro."),
        CompatTest(id: "d.route", area: "Sistema", title: "Rota de áudio identificada como CarPlay",
                   how: "Laboratório → Sistema. Confira se a saída aparece como \"Carro\"."),
        CompatTest(id: "d.screens", area: "Sistema", title: "Telas externas detectadas",
                   how: "Laboratório → Sistema. Anote as telas e funções de cena listadas."),
        CompatTest(id: "c.wired", area: "Conexão", title: "CarPlay com cabo",
                   how: "Repita o roteiro conectado por USB."),
        CompatTest(id: "c.wireless", area: "Conexão", title: "CarPlay sem fio",
                   how: "Repita o roteiro sem fio. Anote quedas e atrasos."),
    ]

    public let store: SharedStore
    public init(store: SharedStore = .shared) { self.store = store }

    public var entries: [String: CompatEntry] { store.value([String: CompatEntry].self, forKey: StoreKey.compat) ?? [:] }

    public func entry(_ id: String) -> CompatEntry { entries[id] ?? CompatEntry(result: .pending, date: .distantPast) }

    public func set(_ id: String, result: CompatResult, note: String, date: Date = Date()) {
        var map = entries
        map[id] = CompatEntry(result: result, note: note, date: date)
        store.set(map, forKey: StoreKey.compat)
    }

    public func reset() { store.remove(StoreKey.compat) }

    public var summary: [CompatResult: Int] {
        var counts: [CompatResult: Int] = [:]
        for test in Self.catalog { counts[entry(test.id).result, default: 0] += 1 }
        return counts
    }

    /// Relatório em Markdown para colar numa issue do GitHub ou numa conversa com o Claude.
    public func report(header: [String]) -> String {
        var lines = ["# Drive Lab · Relatório de compatibilidade", ""]
        lines += header.map { "- \($0)" }
        lines.append("")
        lines.append("| Área | Teste | Resultado | Observação |")
        lines.append("|---|---|---|---|")
        for test in Self.catalog {
            let e = entry(test.id)
            let note = e.note.replacingOccurrences(of: "|", with: "/").replacingOccurrences(of: "\n", with: " ")
            lines.append("| \(test.area) | \(test.title) | \(e.result.title) | \(note) |")
        }
        return lines.joined(separator: "\n")
    }
}
