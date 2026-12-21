import SwiftUI

/// Stepper em cápsula: − | valor | +. Toque ±passo; segurar repete e acelera para ±25 g depois de 600 ms.
/// Tocar no valor abre o campo numérico. Abaixo do mínimo chama `aoZerar` (a tela confirma a remoção).
public struct GramStepper: View {
    @Binding private var valor: Int
    private let passo: Int
    private let minimo: Int
    private let unidade: String
    private let aoZerar: (() -> Void)?

    @State private var editando = false
    @State private var inicioDaRepeticao: Date?
    @State private var ultimoToque: Date?
    @FocusState private var campoFocado: Bool

    public init(valor: Binding<Int>, passo: Int = 5, minimo: Int = 5, unidade: String = "g", aoZerar: (() -> Void)? = nil) {
        _valor = valor
        self.passo = passo
        self.minimo = minimo
        self.unidade = unidade
        self.aoZerar = aoZerar
    }

    public var body: some View {
        HStack(spacing: 0) {
            botao("minus", rotulo: "Diminuir") { mudar(por: -1) }
            centro
            botao("plus", rotulo: "Aumentar") { mudar(por: 1) }
        }
        .frame(height: Metrics.chipHeight)
        .background(Color.fit7.bgFill, in: .capsule)
        .sensoryFeedback(.selection, trigger: valor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quantidade")
        .accessibilityValue("\(valor) \(unidade)")
        .accessibilityAdjustableAction { direcao in
            switch direcao {
            case .increment: mudar(por: 1)
            case .decrement: mudar(por: -1)
            @unknown default: break
            }
        }
    }

    @ViewBuilder private var centro: some View {
        if editando {
            TextField("", value: $valor, format: .number)
                .focused($campoFocado)
                .multilineTextAlignment(.center)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
                .onSubmit { editando = false }
                .onChange(of: campoFocado) { _, focado in if !focado { editando = false } }
                .font(Font.fit7.kpiSmall)
                .frame(minWidth: 58)
                .onAppear { campoFocado = true }
        } else {
            Text("\(valor.formatted(.number.locale(Locale(identifier: "pt_BR")))) \(unidade)")
                .font(Font.fit7.kpiSmall)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(valor)))
                .foregroundStyle(Color.fit7.textPrimary)
                .frame(minWidth: 58)
                .onTapGesture { editando = true }
        }
    }

    private func botao(_ simbolo: String, rotulo: String, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Image(systemName: simbolo)
                .font(Font.fit7.subheadline.weight(.semibold))
                .foregroundStyle(Color.fit7.textPrimary)
                .frame(width: Metrics.touchMin, height: Metrics.chipHeight)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(rotulo)
    }

    private func mudar(por direcao: Int) {
        let agora = Date()
        // Toques seguidos com menos de 0,2 s entre si são a repetição de "segurar".
        if let ultimoToque, agora.timeIntervalSince(ultimoToque) < 0.2 {
            if inicioDaRepeticao == nil { inicioDaRepeticao = ultimoToque }
        } else {
            inicioDaRepeticao = nil
        }
        ultimoToque = agora

        let acelerado = inicioDaRepeticao.map { agora.timeIntervalSince($0) > 0.6 } ?? false
        let novo = valor + direcao * (acelerado ? 25 : passo)
        if novo < minimo {
            aoZerar?()
            return
        }
        withAnimation(.snappy) { valor = novo }
    }
}

#if DEBUG
private struct GramStepperDemo: View {
    @State private var gramas = 80
    var body: some View { GramStepper(valor: $gramas) }
}

#Preview("GramStepper") {
    PreviewTemas { GramStepperDemo() }
}
#endif
