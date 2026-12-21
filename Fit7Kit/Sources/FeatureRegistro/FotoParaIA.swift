import Foundation
#if canImport(UIKit)
import SwiftUI
import UIKit

/// Foto → JPEG de até 1024 px no lado maior: o proxy não precisa de mais e o envio fica rápido em 4G.
enum FotoParaIA {
    static let ladoMaximo: CGFloat = 1024

    static func jpeg(de dados: Data) -> Data? {
        UIImage(data: dados).flatMap(jpeg(de:))
    }

    static func jpeg(de imagem: UIImage) -> Data? {
        let escala = min(1, ladoMaximo / max(imagem.size.width, imagem.size.height))
        let tamanho = CGSize(width: (imagem.size.width * escala).rounded(), height: (imagem.size.height * escala).rounded())
        let formato = UIGraphicsImageRendererFormat.default()
        formato.scale = 1
        let reduzida = UIGraphicsImageRenderer(size: tamanho, format: formato).image { _ in
            imagem.draw(in: CGRect(origin: .zero, size: tamanho))
        }
        return reduzida.jpegData(compressionQuality: 0.7)
    }
}

/// Câmera do sistema (`UIImagePickerController`): devolve a foto ou `nil` se a pessoa cancelar.
struct CameraDoSistema: UIViewControllerRepresentable {
    static var disponivel: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    let aoTerminar: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controlador = UIImagePickerController()
        controlador.sourceType = .camera
        controlador.delegate = context.coordinator
        return controlador
    }

    func updateUIViewController(_: UIImagePickerController, context _: Context) {}

    func makeCoordinator() -> Coordenador { Coordenador(aoTerminar: aoTerminar) }

    @MainActor
    final class Coordenador: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let aoTerminar: (UIImage?) -> Void

        init(aoTerminar: @escaping (UIImage?) -> Void) {
            self.aoTerminar = aoTerminar
        }

        func imagePickerController(_: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            aoTerminar(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_: UIImagePickerController) {
            aoTerminar(nil)
        }
    }
}
#else
/// No macOS (só para `swift test`) não há foto: a galeria devolve os dados sem reduzir.
enum FotoParaIA {
    static func jpeg(de dados: Data) -> Data? { dados }
}
#endif
