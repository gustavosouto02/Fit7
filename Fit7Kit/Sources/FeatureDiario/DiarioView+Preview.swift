import DesignSystem
import Domain
import Foundation
import SwiftUI

#if DEBUG
/// Semana do canvas (hoje = quinta, almoço registrado), só para o preview.
private actor DiarioDeExemplo: RegistroRepository, MetasRepository {
    func metas() async throws -> Metas { Metas(metaDiaria: 1850) }
    func salvar(_: Metas) async throws {}
    func salvar(_: [ItemRegistrado]) async throws {}
    func remover(id _: ItemRegistrado.ID) async throws {}

    func itens(de inicio: Date, ate _: Date) async throws -> [ItemRegistrado] {
        func dia(_ deslocamento: Int, hora: Int = 12) -> Date {
            let base = Calendar.current.date(byAdding: .day, value: deslocamento, to: inicio) ?? inicio
            return Calendar.current.date(bySettingHour: hora, minute: 0, second: 0, of: base) ?? base
        }
        func item(_ nome: String, _ gramas: Double, _ kcal: Double, _ refeicao: Refeicao, em data: Date) -> ItemRegistrado {
            ItemRegistrado(
                data: data,
                refeicao: refeicao,
                nome: nome,
                alimentoID: nil,
                gramas: gramas,
                nutrientes: Nutrientes(kcal: kcal, proteina: kcal * 0.08, carboidrato: kcal * 0.1, gordura: kcal * 0.03)
            )
        }
        return [
            item("Dia inteiro", 0, 1780, .almoco, em: dia(0)),
            item("Dia inteiro", 0, 2090, .almoco, em: dia(1)),
            item("Dia inteiro", 0, 1640, .almoco, em: dia(2)),
            item("Pão francês com ovo", 120, 412, .cafeDaManha, em: dia(3, hora: 8)),
            item("Arroz branco cozido", 95, 122, .almoco, em: dia(3)),
            item("Feijão preto cozido", 75, 58, .almoco, em: dia(3)),
            item("Frango à milanesa", 170, 408, .almoco, em: dia(3)),
            item("Whey protein isolado", 30, 120, .lanche, em: dia(3, hora: 16)),
        ]
    }
}

private struct PresetsDeExemplo: PresetRepository {
    func todos() async throws -> [Preset] {
        [Preset(nome: "Jantar Leve"), Preset(nome: "Café Padrão"), Preset(nome: "Almoço Nutri")]
    }

    func salvar(_: Preset) async throws {}
    func remover(id _: Preset.ID) async throws {}
}

private struct QuintaAsTreze: Relogio {
    var agora: Date {
        let semana = Semana.intervalo(contendo: Date(), inicioSemana: 2)
        return Calendar.current.date(byAdding: .hour, value: 3 * 24 + 13, to: semana.start) ?? Date()
    }
}

#Preview {
    let exemplo = DiarioDeExemplo()
    let relogio = QuintaAsTreze()
    PreviewTemas {
        DiarioView(
            viewModel: DiarioViewModel(
                obterDiario: ObterDiario(registros: exemplo, metas: exemplo, relogio: relogio),
                presets: GerenciarPresets(presets: PresetsDeExemplo()),
                registrarPreset: RegistrarPreset(registros: exemplo, relogio: relogio),
                editar: EditarDiario(registros: exemplo, relogio: relogio),
                relogio: relogio
            ),
            aoAdicionar: { _, _ in }
        )
        .frame(height: 900)
    }
}
#endif
