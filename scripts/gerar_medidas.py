#!/usr/bin/env python3
"""Gera Fit7Kit/Sources/Data/Resources/medidas.json a partir da Tabela de Medidas Referidas do IBGE.

Fonte: IBGE, Pesquisa de Orçamentos Familiares 2008-2009 — Tabela de medidas referidas para os
alimentos consumidos no Brasil (2011). PDF público:
https://biblioteca.ibge.gov.br/visualizacao/livros/liv50000.pdf

Uso:
    pdftotext -layout liv50000.pdf /tmp/medidas.txt
    python3 scripts/gerar_medidas.py /tmp/medidas.txt [--relatorio]

Só entram medidas que a própria fonte descreve ("Arroz cozido - escumadeira média cheia"); as
imputadas (uma "Caneca" de arroz valendo "prato fundo raso") e as derivadas por fração
("1/2 colher de sopa") ficam de fora. Cada alimento da TACO recebe as medidas do alimento do IBGE
com nome e preparo mais parecidos; sem um parecido o bastante, fica só com gramas.
"""

import json
import re
import sys
import unicodedata
from pathlib import Path

BEBIVEIS = {"Bebidas (alcoólicas e não alcoólicas)", "Leite e derivados"}
RAIZ = Path(__file__).resolve().parent.parent
TACO = RAIZ / "Fit7Kit/Sources/Data/Resources/taco.json"
SAIDA = RAIZ / "Fit7Kit/Sources/Data/Resources/medidas.json"

LINHA = re.compile(
    r"^(\s*)(\d{7}) (.+?)\s{2,}(\d{1,3}) (.+?)\s{2,}(\d{1,3}) (.+?)\s{2,}(\d{1,3}) (.+?)\s{2,}([\d.,]+)\s+(\d{1,2})\b\s*(.*)$"
)
CODIGO = re.compile(r"^\s*\d{7} ")
GRUPOS = {"alimento": 3, "preparo": 5, "medida": 7, "padrao": 9, "fonte": 12}
CABECALHO = re.compile(r"Tabela de Medidas|continua|Código e descrição|Quan-|tidade|\(g\)")
SEM_MEDIDA_CASEIRA = {"Grama", "Quilo", "Mililitro", "Litro", "Porção", "Pacote", "Pote", "Lata", "Caixa", "Embalagem"}

PALAVRAS_VAZIAS = {
    "de", "da", "do", "das", "dos", "e", "ou", "com", "sem", "em", "a", "o", "tipo", "1", "2",
    "nao", "se", "aplica", "natural", "industrializado", "industrializada", "qualquer", "marca", "etc",
    "especificado", "especificada", "variedades", "media", "medio", "pele",
}
# Parte do alimento: se a TACO diz "clara", o IBGE precisa dizer também (a unidade é do ovo inteiro).
# O mesmo vale para a forma: suco de laranja não se mede em gomos, nem doce de banana em unidades.
PARTES = {"clara", "gema", "light", "diet", "suco", "doce", "barra", "geleia", "polpa", "farinha", "pure", "compota", "cristalizado", "desidratado", "seco", "vitamina", "chips", "massa"}
# Estado do alimento: cru e pronto não se misturam (uma concha de arroz cozido não serve para o arroz cru).
CRU = {"cru", "crus"}
PRONTO = {"cozido", "assado", "frito", "grelhado", "refogado", "ensopado"}


def normalizar(texto):
    texto = unicodedata.normalize("NFD", texto.lower())
    texto = "".join(c for c in texto if unicodedata.category(c) != "Mn")
    return re.sub(r"[^a-z0-9/ ]+", " ", texto)


# Feminino → masculino nos preparos, para "cozida" casar com "Cozido(a)".
PREPAROS = {"cozido", "assado", "frito", "grelhado", "refogado", "ensopado", "torrado", "cru", "empanado", "defumado"}
# "Arroz, tipo 1" na TACO é o "Arroz (polido, parboilizado)" do IBGE.
SINONIMOS = {"tipo 1": "polido", "tipo 2": "polido"}


def palavras(texto):
    t = normalizar(texto)
    for de, para in SINONIMOS.items():
        t = t.replace(de, f"{de} {para}")
    resultado = set()
    for p in t.replace("/", " ").split():
        if p.endswith("a") and p[:-1] + "o" in PREPAROS:
            p = p[:-1] + "o"
        elif p == "crua":
            p = "cru"
        elif p in ("dietetico", "dietetica"):
            p = "diet"
        if p not in PALAVRAS_VAZIAS and len(p) > 1:
            resultado.add(p)
    return resultado


def extrair(caminho):
    """Uma linha por alimento × preparo × medida. Campos que quebram de linha voltam pela coluna."""
    linhas = Path(caminho).read_text(encoding="utf-8").split("\n")
    registros, i = [], 0
    while i < len(linhas):
        m = LINHA.match(linhas[i])
        if not m:
            i += 1
            continue
        reg = {c: m.group(g).strip() for c, g in GRUPOS.items()}
        reg.update(codigo=m.group(2), gramas=float(m.group(10).replace(".", "").replace(",", ".")))
        inicio = {c: m.start(g) for c, g in GRUPOS.items()}
        j = i + 1
        while j < len(linhas) and not CODIGO.match(linhas[j]) and linhas[j].strip() and not CABECALHO.search(linhas[j]):
            for pedaco in re.finditer(r"\S+(?: \S+)*", linhas[j]):
                campo = min(inicio, key=lambda c: abs(inicio[c] - pedaco.start()))
                if abs(inicio[campo] - pedaco.start()) <= 6:
                    reg[campo] += " " + pedaco.group()
            j += 1
        reg["preparo"] = reg["preparo"].replace("chur- rasco", "churrasco")
        registros.append(reg)
        i = j
    return registros


def variantes(medida):
    partes = normalizar(medida).split()
    if partes and "/" in partes[-1]:
        return [" ".join(partes[:-1] + [alt]) for alt in partes[-1].split("/")]
    return [" ".join(partes)]


def medida_caseira(reg):
    """Nome da medida como a fonte descreve, ou None se ela foi imputada ou derivada."""
    if reg["medida"] in SEM_MEDIDA_CASEIRA:
        return None
    # Líquidos trazem só o recipiente na fonte ("Copo americano"); sólidos, "Alimento - medida".
    descricao = reg["fonte"].split(" - ", 1)[1].strip() if " - " in reg["fonte"] else reg["fonte"].strip()
    d = normalizar(descricao)
    if re.match(r"^\s*\d+\s*/\s*\d+", d):
        return None
    if not any(re.search(r"\b" + re.escape(v) + r"\b", d) for v in variantes(reg["medida"])):
        return None
    return descricao[0].upper() + descricao[1:]


def candidatos(registros):
    """Alimento + preparo do IBGE → palavras e medidas caseiras (sem repetir nome).

    "Banana (ouro, prata, d'água, etc.)": o que está entre parênteses são variedades; elas contam
    quando a TACO cita uma, mas não pesam contra quando não cita. Do preparo vale só o primeiro
    ("Grelhado(a)/brasa/churrasco" → grelhado).
    """
    grupos = {}
    for reg in registros:
        nome = medida_caseira(reg)
        if not nome:
            continue
        chave = (reg["codigo"], reg["preparo"])
        if chave not in grupos:
            variedades = " ".join(re.findall(r"\(([^)]*)\)", reg["alimento"]))
            fora = re.sub(r"\([^)]*\)", " ", reg["alimento"])
            grupos[chave] = {
                "descricao": f'{reg["alimento"]} · {reg["preparo"]}',
                "palavras": palavras(fora) | palavras(reg["preparo"].split("/")[0]),
                "variedades": palavras(variedades) - {"etc"},
                "qualquer_variedade": "etc" in normalizar(variedades).split(),
                "fonte": set(),
                "medidas": {},
            }
        grupo = grupos[chave]
        if " - " in reg["fonte"]:
            grupo["fonte"] |= palavras(reg["fonte"].split(" - ", 1)[0])
        recipiente = " - " not in reg["fonte"]
        grupo["medidas"].setdefault(nome, (reg["gramas"], recipiente))
    return list(grupos.values())


def pontuar(taco_nome, grupo):
    """F1 entre as palavras da TACO e as do alimento + preparo do IBGE.

    A cobertura do nome da TACO aceita também as palavras da fonte ("Arroz cozido"); a precisão
    olha só o nome do IBGE, para "Filhos (bolinho de farinha de trigo e ovos)" não virar "Farinha de trigo".
    """
    alvo = palavras(taco_nome)
    principal = next(iter(p for p in palavras(taco_nome.split(",")[0])), None)
    nome = grupo["palavras"]
    if not alvo or principal is None or principal not in nome:
        return 0.0
    todas = nome | grupo["fonte"]
    # Pó e concentrado só casam com pó: uma concha de creme de arroz pronto não é o creme de arroz em pó.
    if ("po" in alvo) != ("po" in todas):
        return 0.0
    # "Alho, cru" casa com "Alho · Não se aplica": sem preparo no IBGE, cru é o padrão.
    if not (todas & PRONTO) and not (nome & CRU):
        alvo = alvo - CRU
    if not alvo:
        return 0.0
    if (alvo & CRU and todas & PRONTO and not todas & CRU) or (alvo & PRONTO and nome & CRU):
        return 0.0
    if (alvo & PARTES) - todas or ({"diet", "light"} & nome) - alvo:
        return 0.0
    cobertura_extra = alvo & grupo["variedades"]
    faltando = alvo - todas - cobertura_extra
    # Lista de variedades com "etc.": uma variedade que a TACO cita e o IBGE não lista ainda conta.
    if grupo["qualquer_variedade"] and faltando and not cobertura_extra:
        faltando = set(sorted(faltando)[1:])
    cobertura = 1 - len(faltando) / len(alvo)
    precisao = len(alvo & nome) / len(nome)
    return 0.0 if cobertura + precisao == 0 else 2 * cobertura * precisao / (cobertura + precisao)


def gerar(caminho, relatorio=False):
    grupos = candidatos(extrair(caminho))
    taco = json.loads(TACO.read_text(encoding="utf-8"))["alimentos"]
    medidas, linhas_relatorio = {}, []
    for alimento in taco:
        # Sem kcal na tabela, o alimento nem entra na base do app.
        if alimento.get("kcal") is None:
            continue
        melhor = max(grupos, key=lambda g: pontuar(alimento["nome"], g))
        nota = pontuar(alimento["nome"], melhor)
        if nota < 0.7:
            continue
        # Copo, xícara e caneca só para o que se bebe; uma laranja inteira não vai num copo.
        bebida = alimento["categoria"] in BEBIVEIS or "suco" in normalizar(alimento["nome"])
        lista = sorted(
            ({"nome": n, "gramas": g} for n, (g, recipiente) in melhor["medidas"].items() if bebida or not recipiente),
            key=lambda m: m["gramas"],
        )
        if not lista:
            continue
        medidas[f'taco:{alimento["id"]}'] = lista
        linhas_relatorio.append(f'{nota:.2f}  {alimento["nome"]}  ←  {melhor["descricao"]}  →  ' + "; ".join(f'{m["nome"]} {m["gramas"]:g} g' for m in lista))
    saida = {
        "fonte": "IBGE, Pesquisa de Orçamentos Familiares 2008-2009: tabela de medidas referidas para os alimentos consumidos no Brasil (2011)",
        "medidas": medidas,
    }
    SAIDA.write_text(json.dumps(saida, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    if relatorio:
        print("\n".join(linhas_relatorio))
    print(f"{len(medidas)} de {len(taco)} alimentos da TACO com medidas caseiras → {SAIDA.relative_to(RAIZ)}", file=sys.stderr)


if __name__ == "__main__":
    gerar(sys.argv[1], relatorio="--relatorio" in sys.argv)
