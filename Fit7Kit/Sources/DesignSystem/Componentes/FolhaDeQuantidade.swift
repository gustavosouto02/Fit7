import Core
import SwiftUI

/// Quanto do alimento: kcal da quantidade, número editável com −/+, atalhos e a lista de medidas (Gramas primeiro).
/// Vai num sheet de altura média; usada na Busca, na revisão da IA, no editor de preset e no Diário.
/// Não conhece o domínio: recebe medidas como nome + gramas e devolve a medida escolhida e o número.
public struct FolhaDeQuantidade: View {
    public struct Medida: Identifiable, Hashable, Sendable {
        public var id: String { nome }
        public let nome: String
        public let gramas: Double

        public init(nome: String, gramas: Double) {
            self.nome = nome
            self.gramas = gramas
        }
    }

    /// Nutrientes por 100 g, para mostrar kcal e macros da quantidade escolhida.
    public struct PorCemGramas: Sendable {
        let kcal: Double
        let proteina: Double
        let carboidrato: Double
        let gordura: Double

        public init(kcal: Double, proteina: Double, carboidrato: Double, gordura: Double) {
            self.kcal = kcal
            self.proteina = proteina
            self.carboidrato = carboidrato
            self.gordura = gordura
        }
    }

    private let titulo: String
    private let detalhe: String
    private let porCem: PorCemGramas
    private let medidas: [Medida]
    private let botao: String
    private let aoConfirmar: (_ medida: Medida?, _ numero: Double) -> Void
    private let aoApagar: (() -> Void)?

    /// `nil` = Gramas.
    @State private var medida: Medida?
    @State private var numero: Double
    @State private var editando = false
    /// O que está no campo enquanto a pessoa digita ("150", "1,5"). Cada número válido já vale para a kcal.
    @State private var texto = ""
    @FocusState private var campoFocado: Bool

    /// - Parameters:
    ///   - medidaInicial: `nil` começa em gramas, com `numero` gramas.
    ///   - aoConfirmar: medida escolhida (`nil` = gramas) e o número (de medidas ou de gramas).
    public init(
        titulo: String,
        detalhe: String,
        porCemGramas: PorCemGramas,
        medidas: [Medida],
        medidaInicial: Medida?,
        numeroInicial: Double,
        botao: String,
        aoApagar: (() -> Void)? = nil,
        aoConfirmar: @escaping (_ medida: Medida?, _ numero: Double) -> Void
    ) {
        self.titulo = titulo
        self.detalhe = detalhe
        porCem = porCemGramas
        self.medidas = medidas
        self.botao = botao
        self.aoConfirmar = aoConfirmar
        self.aoApagar = aoApagar
        _medida = State(initialValue: medidaInicial)
        _numero = State(initialValue: numeroInicial)
    }

    private var gramas: Double { medida.map { numero * $0.gramas } ?? numero }
    private var passo: Double { medida == nil ? 10 : 0.5 }
    /// Atalhos de um toque, como no MacroFactor e no Yazio.
    private var atalhos: [Double] { medida == nil ? [50, 100, 150, 200] : [0.5, 1, 1.5, 2] }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s4) {
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                    .font(Font.fit7.headline)
                    .foregroundStyle(Color.fit7.textPrimary)
                    .lineLimit(2)
                Text(detalhe)
                    .font(Font.fit7.caption)
                    .foregroundStyle(Color.fit7.textSecondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom) {
                    resumo
                    Spacer(minLength: Spacing.s3)
                    stepper
                }
                VStack(alignment: .leading, spacing: Spacing.s3) {
                    resumo
                    stepper
                }
            }
            linhaDeAtalhos
            listaDeMedidas
            Spacer(minLength: 0)
            Button(botao) { aoConfirmar(medida, numero) }
                .buttonStyle(.fit7Primario)
            if let aoApagar {
                // Item já registrado: apagar mora aqui, ao lado de salvar. O Diário mostra "Desfazer" em seguida.
                Button(role: .destructive, action: aoApagar) {
                    Text("Apagar")
                        .font(Font.fit7.body.weight(.semibold))
                        .foregroundStyle(Color.fit7.negative)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(Spacing.s4)
        .background(Color.fit7.bgElevated)
        .sensoryFeedback(.selection, trigger: numero)
        #if os(iOS)
        .toolbar {
            // O teclado numérico não tem tecla de retorno.
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK") { campoFocado = false }
                    .fontWeight(.semibold)
            }
        }
        #endif
    }

    private var resumo: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.s1) {
                Text(Formatadores.kcal(porCem.kcal * gramas / 100))
                    .font(Font.fit7.kpiLarge)
                    .contentTransition(.numericText())
                Text("kcal")
                    .font(Font.fit7.subheadline)
                    .foregroundStyle(Color.fit7.textSecondary)
            }
            Text(
                "\(Formatadores.gramas(gramas)) g · P \(Formatadores.gramas(porCem.proteina * gramas / 100))"
                    + " · C \(Formatadores.gramas(porCem.carboidrato * gramas / 100))"
                    + " · G \(Formatadores.gramas(porCem.gordura * gramas / 100))"
            )
            .font(Font.fit7.footnote)
            .foregroundStyle(Color.fit7.textSecondary)
        }
        .monospacedDigit()
        .foregroundStyle(Color.fit7.textPrimary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Formatadores.kcal(porCem.kcal * gramas / 100)) quilocalorias, \(Formatadores.gramas(gramas)) gramas")
    }

    private var stepper: some View {
        HStack(spacing: 0) {
            botaoDoStepper("minus", rotulo: "Menos") { mudar(numero - passo) }
            centroDoStepper
            botaoDoStepper("plus", rotulo: "Mais") { mudar(numero + passo) }
        }
        .frame(height: Metrics.chipHeight)
        .background(Color.fit7.bgFill, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quantidade")
        .accessibilityValue(medida == nil ? "\(Formatadores.gramas(numero)) gramas" : Formatadores.fracao(numero))
        .accessibilityAdjustableAction { direcao in
            switch direcao {
            case .increment: mudar(numero + passo)
            case .decrement: mudar(numero - passo)
            @unknown default: break
            }
        }
    }

    /// Toque no número abre o teclado, em gramas ou na medida (decimal com vírgula).
    @ViewBuilder private var centroDoStepper: some View {
        if editando {
            TextField("", text: $texto)
                .focused($campoFocado)
                .multilineTextAlignment(.center)
                #if os(iOS)
                .keyboardType(medida == nil ? .numberPad : .decimalPad)
                #endif
                .onChange(of: texto) { _, novo in
                    if let valor = Self.valor(de: novo), valor > 0 { numero = min(valor, medida == nil ? 5000 : 50) }
                }
                .onChange(of: campoFocado) { _, focado in if !focado { editando = false } }
                .font(Font.fit7.kpiSmall)
                .monospacedDigit()
                .frame(minWidth: 72)
                .onAppear { campoFocado = true }
        } else {
            Text(medida == nil ? "\(Formatadores.gramas(numero)) g" : Formatadores.fracao(numero))
                .font(Font.fit7.kpiSmall)
                .monospacedDigit()
                .contentTransition(.numericText())
                .frame(minWidth: 72, minHeight: Metrics.chipHeight)
                .contentShape(.rect)
                .onTapGesture {
                    texto = numero.formatted(.number.precision(.fractionLength(0 ... 2)).grouping(.never).locale(Formatadores.locale))
                    editando = true
                }
                .accessibilityHint("Toque para digitar")
        }
    }

    private func mudar(_ valor: Double) {
        campoFocado = false
        numero = max(passo, valor)
    }

    /// "1,5", "1.5" ou "150" → número; vazio ou inválido → `nil`.
    static func valor(de texto: String) -> Double? {
        Double(texto.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }

    private func botaoDoStepper(_ simbolo: String, rotulo: String, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Image(systemName: simbolo)
                .font(Font.fit7.body.weight(.semibold))
                .frame(width: Metrics.touchMin, height: Metrics.chipHeight)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // Segurar repete, como o Stepper do sistema.
        .buttonRepeatBehavior(.enabled)
        .foregroundStyle(Color.fit7.textPrimary)
        .accessibilityLabel(rotulo)
    }

    /// Trocar de medida mantém o que já foi escolhido: em gramas, as gramas de agora; numa medida, 1.
    private func escolher(_ opcao: Medida?) {
        guard opcao != medida else { return }
        campoFocado = false
        withAnimation(.snappy) {
            if opcao == nil {
                numero = gramas.rounded()
            } else {
                numero = 1
            }
            medida = opcao
        }
    }
}

extension FolhaDeQuantidade {
    private var linhaDeAtalhos: some View {
        HStack(spacing: Spacing.s2) {
            ForEach(atalhos, id: \.self) { valor in
                let marcado = abs(valor - numero) < 0.001
                Button {
                    campoFocado = false
                    withAnimation(.snappy) { numero = valor }
                } label: {
                    Text(medida == nil ? "\(Formatadores.gramas(valor)) g" : Formatadores.fracao(valor))
                        .font(Font.fit7.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(marcado ? Color.fit7.textOnInverse : Color.fit7.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: Metrics.chipHeight)
                        .background(marcado ? Color.fit7.inverseBg : Color.fit7.bgFill, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(marcado ? .isSelected : [])
            }
        }
    }

    private var listaDeMedidas: some View {
        VStack(alignment: .leading, spacing: Spacing.s2) {
            Text("Medida")
                .font(Font.fit7.footnote)
                .foregroundStyle(Color.fit7.textSecondary)
            ScrollView {
                VStack(spacing: 0) {
                    linha(nil)
                    ForEach(medidas) { medida in
                        Divider().overlay(Color.fit7.borderHairline)
                        linha(medida)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Color.fit7.bgSurface, in: .rect(cornerRadius: Radius.lg, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Color.fit7.borderHairline))
        }
    }

    private func linha(_ opcao: Medida?) -> some View {
        let marcada = opcao == medida
        return Button {
            escolher(opcao)
        } label: {
            HStack(spacing: Spacing.s3) {
                Text(opcao?.nome ?? "Gramas")
                    .font(Font.fit7.callout)
                    .foregroundStyle(Color.fit7.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: Spacing.s2)
                if let opcao {
                    Text("\(Formatadores.gramas(opcao.gramas)) g")
                        .font(Font.fit7.callout)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                }
                Image(systemName: "checkmark")
                    .font(Font.fit7.footnote.weight(.bold))
                    .foregroundStyle(Color.fit7.positive)
                    .opacity(marcada ? 1 : 0)
            }
            .padding(.horizontal, Spacing.s4)
            .frame(minHeight: Metrics.touchMin)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(marcada ? .isSelected : [])
    }
}

#Preview("FolhaDeQuantidade") {
    PreviewTemas {
        FolhaDeQuantidade(
            titulo: "Frango, peito, sem pele, grelhado",
            detalhe: "TACO",
            porCemGramas: .init(kcal: 159, proteina: 32, carboidrato: 0, gordura: 2.5),
            medidas: [.init(nome: "Filé médio", gramas: 100), .init(nome: "Peito médio", gramas: 180)],
            medidaInicial: .init(nome: "Filé médio", gramas: 100),
            numeroInicial: 1,
            botao: "Adicionar ao Almoço",
            aoConfirmar: { _, _ in }
        )
        .frame(height: 560)
    }
}
