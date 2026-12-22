@testable import Data
import Domain
import Foundation
import Testing

@Suite("Medidas caseiras")
struct MedidasTests {
    /// O arquivo gerado do IBGE: medidas da própria fonte, casadas com alimentos que existem na TACO.
    @Test func tabelaDoIBGECasadaComATaco() async throws {
        let url = try #require(Bundle.module.url(forResource: "medidas", withExtension: "json"))
        let dados = try Foundation.Data(contentsOf: url)
        let tabela = try JSONDecoder().decode(MedidasDTO.self, from: dados)
        let taco = TacoAlimentoRepository()

        #expect(tabela.medidas.count > 250)
        for (id, medidas) in tabela.medidas {
            let alimento = try await taco.alimento(id: id)
            #expect(alimento != nil, "\(id) não existe na TACO")
            #expect(medidas.allSatisfy { !$0.nome.isEmpty && $0.gramas > 0 }, "\(id) tem medida vazia")
        }

        let repositorio = MedidasIBGERepository()
        let arroz = await repositorio.medidas(de: "taco:3") // Arroz, tipo 1, cozido
        #expect(arroz.first { $0.nome == "Colher de arroz cheia" }?.gramas == 45)
        #expect(arroz.first { $0.nome == "Escumadeira média cheia" }?.gramas == 85)
        let frango = await repositorio.medidas(de: "taco:410") // Frango, peito, sem pele, grelhado
        #expect(frango.first { $0.nome == "Filé médio" }?.gramas == 100)
    }

    /// Plano primeiro, depois o IBGE; a medida escolhida volta marcada na próxima vez.
    @Test func ultimaMedidaUsadaVoltaMarcada() async throws {
        let obter = ObterMedidas(base: MedidasIBGERepository(), preferencia: PreferenciaDeMedidaEmMemoria())
        let doPlano = Medida(nome: "2 Colher(es) de arroz cheia(s)", gramas: 90, origem: .plano)

        let primeira = await obter(alimentoID: "taco:3", extras: [doPlano])
        #expect(primeira.medidas.first == doPlano)
        #expect(primeira.medidas.contains { $0.nome == "Colher de arroz cheia" && $0.origem == .ibge })
        #expect(primeira.inicial == .gramas(100))

        let colher = try #require(primeira.medidas.first { $0.nome == "Colher de arroz cheia" })
        await obter.lembrar(Quantidade(numero: 1.5, medida: colher), de: "taco:3")

        let segunda = await obter(alimentoID: "taco:3", extras: [doPlano])
        #expect(segunda.inicial == Quantidade(numero: 1, medida: colher))
        #expect(segunda.inicial.gramas == 45)
    }

    /// A medida não pode se perder no banco nem duplicar o item ao mudar a quantidade.
    @Test func quantidadePersisteEAtualizaSemDuplicar() async throws {
        let repositorio = try SwiftDataRegistroRepository.criar(container: Fit7Persistencia.container(emMemoria: true))
        let editar = EditarDiario(registros: repositorio)
        let data = Date(timeIntervalSince1970: 1_766_000_000)
        let colher = Medida(nome: "Colher de arroz cheia", gramas: 45, origem: .ibge)
        let arroz = ItemRegistrado(
            data: data, refeicao: .almoco, nome: "Arroz, tipo 1, cozido", alimentoID: "taco:3",
            gramas: 90, nutrientes: Nutrientes(kcal: 115.2, proteina: 2.3, carboidrato: 25.3, gordura: 0.2),
            quantidade: Quantidade(numero: 2, medida: colher)
        )
        try await repositorio.salvar([arroz])

        try await editar.alterarQuantidade(arroz, para: Quantidade(numero: 1.5, medida: colher))

        let salvos = try await repositorio.itens(de: data, ate: data.addingTimeInterval(86_400))
        #expect(salvos.count == 1)
        #expect(salvos.first?.quantidade == Quantidade(numero: 1.5, medida: colher))
        #expect(salvos.first?.gramas == 67.5)
        #expect(salvos.first.map { ($0.nutrientes.kcal * 10).rounded() / 10 } == 86.4) // 128 kcal/100 g × 67,5 g
    }
}
