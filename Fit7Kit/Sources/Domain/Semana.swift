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
        }
        return dias
    }
}
