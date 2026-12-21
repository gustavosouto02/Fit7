import Core
import Foundation

// Clientes técnicos entram aqui: HealthKit, proxy de IA (fit7-proxy), TACO,
// Open Food Facts, PDFKit + Vision (OCR) e Speech. Nenhum tipo daqui chega às Features.

/// Configuração do proxy de IA. A chave do Gemini fica no servidor, nunca no app.
public struct ProxyConfiguracao: Sendable {
    public let urlBase: URL

    public init(urlBase: URL) {
        self.urlBase = urlBase
    }
}
