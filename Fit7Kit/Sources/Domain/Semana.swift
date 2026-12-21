import Foundation

/// Intervalos de calendário usados pelas regras da semana.
public enum Semana {
    /// Os 7 dias que contêm `data`, começando no dia da semana de `inicioSemana` (1 = domingo).
    public static func intervalo(contendo data: Date, inicioSemana: Int, calendario: Calendar = .current) -> DateInterval {
        var calendario = calendario
        calendario.firstWeekday = inicioSemana
        if let semana = calendario.dateInterval(of: .weekOfYear, for: data) {
            return semana
        }
        let inicio = calendario.startOfDay(for: data)
        return DateInterval(start: inicio, duration: 7 * 86_400)
    }

    /// Soma o consumo por dia e junta o gasto do mesmo dia. Só dias com item ficam `registrado`.
    public static func dias(
        itens: [ItemRegistrado],
        gastos: [GastoDiario],
        calendario: Calendar = .current
    ) -> [Date: Dia] {
        var dias: [Date: Dia] = [:]
        for item in itens {
            let chave = calendario.startOfDay(for: item.data)
            dias[chave, default: Dia(data: chave, consumo: 0)].consumo += item.nutrientes.kcal
        }
        // Gasto sem nenhum item no dia: o dia continua sem registro.
        for gasto in gastos {
            let chave = calendario.startOfDay(for: gasto.data)
            dias[chave, default: .semRegistro(chave)].basal += gasto.basal
            dias[chave, default: .semRegistro(chave)].ativo += gasto.ativo
            if gasto.fonte == .tmb { dias[chave, default: .semRegistro(chave)].gastoEstimado = true }
        }
        return dias
    }

    /// Todo dia da semana antes de `hoje` é fechado; sem registro, ele entra como `.semRegistro` (neutro).
    public static func fechados(
        dias: [Date: Dia],
        semana: DateInterval,
        hoje: Date,
        calendario: Calendar = .current
    ) -> [Dia] {
        var fechados: [Dia] = []
        var cursor = calendario.startOfDay(for: semana.start)
        while cursor < hoje {
            fechados.append(dias[cursor] ?? .semRegistro(cursor))
            guard let proximo = calendario.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = proximo
        }
        return fechados
    }

    /// Os 7 dias da semana, do início ao fim.
    public static func datas(_ semana: DateInterval, calendario: Calendar = .current) -> [Date] {
        let inicio = calendario.startOfDay(for: semana.start)
        return (0 ..< 7).compactMap { calendario.date(byAdding: .day, value: $0, to: inicio) }
    }

    /// Completa o gasto dos dias sem dados do Apple Saúde com a TMB.
    /// Hoje recebe a TMB proporcional ao horário (às 18h, 75% dela).
    public static func comTMB(
        _ gastos: [GastoDiario],
        semana: DateInterval,
        agora: Date,
        tmb: Double,
        calendario: Calendar = .current
    ) -> [GastoDiario] {
        let hoje = calendario.startOfDay(for: agora)
        var porDia: [Date: GastoDiario] = [:]
        for gasto in gastos where gasto.basal > 0 {
            porDia[calendario.startOfDay(for: gasto.data)] = gasto
        }
        return datas(semana, calendario: calendario).filter { $0 <= hoje }.map { dia in
            if let gasto = porDia[dia] { return gasto }
            let ativo = gastos.first { calendario.isDate($0.data, inSameDayAs: dia) }?.ativo ?? 0
            let fracao = dia == hoje ? min(agora.timeIntervalSince(hoje) / 86_400, 1) : 1
            return GastoDiario(data: dia, basal: tmb * fracao, ativo: ativo, fonte: .tmb)
        }
    }
}
