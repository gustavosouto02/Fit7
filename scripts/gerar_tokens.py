#!/usr/bin/env python3
"""Gera Fit7Kit/Sources/DesignSystem/Tokens.swift a partir de design/tokens.json.

O app é sempre escuro: só os valores "dark" viram código; os "light" do JSON são ignorados.

Uso: python3 scripts/gerar_tokens.py
A CI roda este script e falha se o arquivo gerado mudar (tokens.json e Swift fora de sincronia).
"""
import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ENTRADA = RAIZ / "design" / "tokens.json"
SAIDA = RAIZ / "Fit7Kit" / "Sources" / "DesignSystem" / "Tokens.swift"

ESTILOS = {34: "largeTitle", 28: "title", 22: "title2", 20: "title3", 16: "callout", 15: "subheadline",
           13: "footnote", 12: "caption", 11: "caption2"}
PESOS = {400: "regular", 500: "medium", 600: "semibold", 700: "bold"}


def camel(nome: str) -> str:
    partes = nome.split("-")
    return partes[0] + "".join(p[:1].upper() + p[1:] for p in partes[1:])


def rgba(valor: str) -> str:
    valor = valor.strip()
    if valor.startswith("#"):
        h = valor[1:]
        return f"RGBA(0x{h.upper()})"
    m = re.fullmatch(r"rgba\((\d+),\s*(\d+),\s*(\d+),\s*([\d.]+)\)", valor)
    if not m:
        raise ValueError(f"cor não suportada: {valor}")
    r, g, b, a = m.groups()
    return f"RGBA(0x{int(r):02X}{int(g):02X}{int(b):02X}, alpha: {float(a)})"


def px(valor: str) -> str:
    return valor.removesuffix("px")


def estilo_texto(s: dict, familia: str) -> str:
    tamanho = int(px(s["fontSize"]))
    peso = PESOS[s["fontWeight"]]
    design = "rounded" if familia == "rounded" else "default"
    if s["name"] == "kpi-hero":
        return f".system(size: {tamanho}, weight: .{peso}, design: .{design})"
    estilo = ESTILOS.get(tamanho)
    if tamanho == 17:
        estilo = "headline" if s["name"] == "headline" else "body"
    if estilo is None:
        raise ValueError(f"sem estilo de texto para {s['name']} ({tamanho}pt)")
    return f".system(.{estilo}, design: .{design}, weight: .{peso})"


def gerar(t: dict) -> str:
    linhas = [
        "// GERADO por scripts/gerar_tokens.py a partir de design/tokens.json. Não edite à mão.",
        "",
        "import CoreGraphics",
        "import SwiftUI",
        "",
        "/// Cores do Fit7 (o app é sempre escuro). Acesse por `Color.fit7.<token>`.",
        "public struct Fit7Cores: Sendable {",
        "    public init() {}",
        "",
    ]
    for c in t["color"]["tokens"]:
        v = c["value"]
        uso = c.get("usage", "").split(".")[0].strip()
        if uso:
            linhas.append(f"    /// {uso}.")
        linhas.append(f"    public let {camel(c['name'])} = Color({rgba(v['dark'])})")
    linhas += ["}", "", "/// Tipografia do Fit7. Acesse por `Font.fit7.<token>`; todas escalam com Dynamic Type,",
               "/// exceto `kpiHero`, que o `KPIValue` escala com `@ScaledMetric`.",
               "public struct Fit7Fontes: Sendable {", "    public init() {}", ""]
    for g in t["type"]["groups"]:
        for s in g["styles"]:
            familia = s.get("family", g.get("family"))
            linhas.append(f"    public let {camel(s['name'])}: Font = {estilo_texto(s, familia)}")
    hero = next(s for g in t["type"]["groups"] for s in g["styles"] if s["name"] == "kpi-hero")
    linhas += ["", f"    /// Tamanho base do `kpiHero`, para escalar com `@ScaledMetric`.",
               f"    public let kpiHeroTamanho: CGFloat = {px(hero['fontSize'])}", "}", ""]

    def enum_metrica(nome: str, doc: str, tokens: list, prefixo: str, transformar) -> list:
        saida = [f"/// {doc}", f"public enum {nome} {{"]
        for tk in tokens:
            saida.append(f"    public static let {transformar(tk['name'].removeprefix(prefixo))}: CGFloat = {px(tk['value'])}")
        return saida + ["}", ""]

    linhas += enum_metrica("Spacing", "Espaçamentos da grade de 4/8 pt.", t["spacing"]["tokens"], "space-", lambda n: f"s{n}")
    linhas += enum_metrica("Radius", "Raios de canto (use com `style: .continuous`).", t["radius"]["tokens"], "radius-", camel)
    linhas += enum_metrica("Metrics", "Medidas fixas: alvos de toque, alturas de controles.", t["size"]["tokens"], "", camel)
    linhas += ["public extension Color {", "    static let fit7 = Fit7Cores()", "}", "",
               "public extension Font {", "    static let fit7 = Fit7Fontes()", "}", ""]
    return "\n".join(linhas)


if __name__ == "__main__":
    SAIDA.write_text(gerar(json.loads(ENTRADA.read_text(encoding="utf-8"))), encoding="utf-8")
    print(f"Gerado {SAIDA.relative_to(RAIZ)}")
