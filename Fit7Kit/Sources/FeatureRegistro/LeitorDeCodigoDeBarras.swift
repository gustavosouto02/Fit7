#if os(iOS)
import SwiftUI
import VisionKit

/// Câmera que lê EAN/UPC e devolve o primeiro código reconhecido. Só no iPhone de verdade.
struct LeitorDeCodigoDeBarras: UIViewControllerRepresentable {
    let aoLer: @MainActor (String) -> Void

    @MainActor static var disponivel: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let leitor = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            isHighlightingEnabled: true
        )
        leitor.delegate = context.coordinator
        return leitor
    }

    func updateUIViewController(_ leitor: DataScannerViewController, context _: Context) {
        if !leitor.isScanning {
            try? leitor.startScanning()
        }
    }

    static func dismantleUIViewController(_ leitor: DataScannerViewController, coordinator _: Coordinator) {
        leitor.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(aoLer: aoLer)
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let aoLer: @MainActor (String) -> Void
        private var lido = false

        init(aoLer: @escaping @MainActor (String) -> Void) {
            self.aoLer = aoLer
        }

        func dataScanner(_: DataScannerViewController, didAdd itens: [RecognizedItem], allItems _: [RecognizedItem]) {
            guard !lido else { return }
            for item in itens {
                if case let .barcode(codigo) = item, let valor = codigo.payloadStringValue {
                    lido = true
                    aoLer(valor)
                    return
                }
            }
        }
    }
}
#endif
