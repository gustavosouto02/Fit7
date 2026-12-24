import DesignSystem
import Domain
import SwiftUI

// Ponte Domain ↔ componente da folha de quantidade. O mesmo arquivo existe em FeatureRegistro, FeatureAjustes e
// FeatureDiario: features não importam umas às outras, e o DesignSystem não conhece o domínio.

extension FolhaDeQuantidade {
    /// Folha para um alimento: medidas de `opcoes` (Gramas sempre primeiro) e a quantidade inicial dela.
    init(
        titulo: String,
        detalhe: String,
        porCemGramas: Nutrientes,
        opcoes: OpcoesDeQuantidade,
        botao: String,
        aoApagar: (() -> Void)? = nil,
        aoConfirmar: @escaping (Quantidade) -> Void
    ) {
        let medidas = opcoes.medidas
        self.init(
            titulo: titulo,
            detalhe: detalhe,
            porCemGramas: .init(
                kcal: porCemGramas.kcal,
                proteina: porCemGramas.proteina,
                carboidrato: porCemGramas.carboidrato,
                gordura: porCemGramas.gordura
            ),
            medidas: medidas.map { Medida(nome: $0.nome, gramas: $0.gramas) },
            medidaInicial: opcoes.inicial.medida.map { Medida(nome: $0.nome, gramas: $0.gramas) },
            numeroInicial: opcoes.inicial.numero,
            botao: botao,
            aoApagar: aoApagar,
            aoConfirmar: { escolhida, numero in
                let medida = escolhida.flatMap { escolhida in medidas.first { $0.nome == escolhida.nome } }
                aoConfirmar(Quantidade(numero: numero, medida: medida))
            }
        )
    }
}
