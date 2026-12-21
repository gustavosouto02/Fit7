import CoreGraphics
import Foundation
import ImageIO
#if canImport(PDFKit)
import PDFKit
#endif
#if canImport(Vision)
import Vision
#endif

/// Texto de um PDF ou imagem. PDF com texto vem pelo PDFKit; PDF escaneado e foto passam pelo OCR do Vision.
public struct LeitorDeDocumentoClient: Sendable {
    public struct Lido: Sendable, Equatable {
        public let texto: String
        public let paginas: Int
    }

    public enum Erro: Error, Equatable {
        case arquivoIlegivel
    }

    public init() {}

    public func ler(_ arquivo: URL) async throws -> Lido {
        let acessou = arquivo.startAccessingSecurityScopedResource()
        defer { if acessou { arquivo.stopAccessingSecurityScopedResource() } }

        if arquivo.pathExtension.lowercased() == "pdf" {
            return try await lerPDF(arquivo)
        }
        guard let imagem = Self.imagem(de: arquivo) else { throw Erro.arquivoIlegivel }
        return try Lido(texto: Self.ocr(imagem), paginas: 1)
    }

    private func lerPDF(_ arquivo: URL) async throws -> Lido {
        #if canImport(PDFKit)
        guard let documento = PDFDocument(url: arquivo) else { throw Erro.arquivoIlegivel }
        let paginas = (0 ..< documento.pageCount).compactMap { documento.page(at: $0) }
        let texto = paginas.compactMap(\.string).joined(separator: "\n\u{000C}")
        // Menos de 40 letras por página: é escaneado, então vai pelo OCR.
        if texto.filter(\.isLetter).count >= paginas.count * 40 {
            return Lido(texto: texto, paginas: paginas.count)
        }
        var lido: [String] = []
        for pagina in paginas {
            if let imagem = Self.imagem(de: pagina) {
                let texto = try Self.ocr(imagem)
                lido.append(texto)
            }
        }
        return Lido(texto: lido.joined(separator: "\n\u{000C}"), paginas: paginas.count)
        #else
        throw Erro.arquivoIlegivel
        #endif
    }

    private static func imagem(de arquivo: URL) -> CGImage? {
        guard let fonte = CGImageSourceCreateWithURL(arquivo as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(fonte, 0, nil)
    }

    #if canImport(PDFKit)
    /// Página renderizada a 2× para o OCR.
    private static func imagem(de pagina: PDFPage) -> CGImage? {
        let caixa = pagina.bounds(for: .mediaBox)
        let escala: CGFloat = 2
        let largura = Int(caixa.width * escala)
        let altura = Int(caixa.height * escala)
        guard let contexto = CGContext(
            data: nil,
            width: largura,
            height: altura,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        contexto.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        contexto.fill(CGRect(x: 0, y: 0, width: largura, height: altura))
        contexto.scaleBy(x: escala, y: escala)
        pagina.draw(with: .mediaBox, to: contexto)
        return contexto.makeImage()
    }
    #endif

    /// OCR em português, uma linha por linha reconhecida, de cima para baixo. Síncrono: roda fora da main
    /// porque `ler` é chamado de um caso de uso assíncrono.
    private static func ocr(_ imagem: CGImage) throws -> String {
        #if canImport(Vision)
        let pedido = VNRecognizeTextRequest()
        pedido.recognitionLevel = .accurate
        pedido.recognitionLanguages = ["pt-BR"]
        pedido.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: imagem).perform([pedido])
        return (pedido.results ?? [])
            .sorted { $0.boundingBox.maxY > $1.boundingBox.maxY }
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
        #else
        return ""
        #endif
    }
}
