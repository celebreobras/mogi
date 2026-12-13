import Foundation
import ActivityKit

/// Live Activity do estacionamento. No iOS 26+ ela aparece no Dashboard do CarPlay
/// (somente exibição, sem toque), usando a família `.small`.
struct ParkingActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
    }
    var placeName: String
}

enum ParkingActivityController {
    /// Sincroniza a Live Activity com o estado do cronômetro e descreve o resultado.
    /// A extensão de widgets não pode iniciar Live Activities; nela o código é omitido.
    @discardableResult
    static func sync(start: Date?, placeName: String) async -> String {
        #if WIDGET_EXTENSION
        return "não iniciada pela extensão"
        #else
        let current = Activity<ParkingActivityAttributes>.activities
        if let start {
            if current.contains(where: { $0.content.state.start == start }) { return "já ativa" }
            for activity in current { await activity.end(nil, dismissalPolicy: .immediate) }
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return "Live Activities desativadas nos Ajustes" }
            do {
                _ = try Activity.request(
                    attributes: ParkingActivityAttributes(placeName: placeName),
                    content: ActivityContent(state: .init(start: start), staleDate: nil),
                    pushType: nil)
                return "iniciada"
            } catch {
                return "falhou: \(error.localizedDescription)"
            }
        } else {
            for activity in current { await activity.end(nil, dismissalPolicy: .immediate) }
            return current.isEmpty ? "nenhuma ativa" : "encerrada"
        }
        #endif
    }
}
