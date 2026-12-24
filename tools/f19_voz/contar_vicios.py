"""F19-01: conta marcas de texto de IA em pt-BR nas respostas gravadas.

Uso: python tools/f19_voz/contar_vicios.py RESPOSTAS.jsonl [--detalhes]
O contador só aponta: uma marca isolada pode ser fala normal. O que vale olhar é
a taxa entre duas medições e as falas com duas ou mais marcas diferentes.
"""
import argparse
import collections
import json
import re
import sys

ROTULO = re.compile(r"^[ \t]*\*\*[^*\n:]{1,60}(?::\*\*|\*\*[ \t]*:)[ \t]*", re.M)
CITACAO = re.compile(r"“[^”\n]*”|\"[^\"\n]*\"|«[^»\n]*»|`[^`\n]*`")
_I = re.I | re.M

# Números = padrões do Humanizer 5.0.2 que deram origem à marca.
MARCAS = {
    "abertura_ensaiada": re.compile(  # 4, 22
        r"\A\W*(?:(?:que )?(?:ótima|excelente|boa) (?:pergunta|ideia|reflexão)|claro!|com certeza!|"
        r"vamos lá|aqui vai|a verdade é que|olha só|"
        r"que (?:\w+ )?(?:conquista|notícia|peso|legal|bacana|bonit[oa]|incrível|delícia|maravilha)\b)", _I),
    "oferta_padrao": re.compile(  # 22
        r"\b(?:se (?:você )?(?:quiser|precisar|preferir)|em que posso|"
        r"(?:é só|pode) (?:me )?(?:chamar|avisar|falar)|estou (?:aqui|à disposição)|"
        r"tô (?:por )?aqui|espero (?:ter ajudado|que ajude)|quer que eu)\b", _I),
    "nao_so_x": re.compile(  # 1
        r"\bnão (?:é|foi|era|se trata de|está|tá) (?:só|apenas|somente)\b|\bnão se trata d|"
        r"\bnão é [^.,!?\n]{2,40}, é\b|\bmexe com (?:muito )?mais (?:do )?que\b|"
        r"\bmais do que [^.!?\n]{2,50}, (?:é|foi)\b|\bmenos sobre\b[^.!?\n]{2,60}\bmais sobre\b", _I),
    "frase_de_efeito": re.compile(  # 2, 3
        r"\bno fim das contas\b|\bno fundo, (?:é|isso|a gente|o que)|\be (?:isso|tudo bem),? (?:já )?"
        r"(?:é o que importa|diz muito|importa|conta muito)|\bisso (?:já )?(?:diz muito|é o que importa)|"
        r"\bé sobre [^.!?\n]{2,60}\.|\bo que (?:realmente|de fato) importa\b", _I),
    "significado_inflado": re.compile(  # 13
        r"\b(?:um|grande|verdadeiro) (?:marco|divisor de águas)\b|\bpasso (?:muito )?(?:importante|enorme)\b|"
        r"\b(?:conquista|vitória) (?:e tanto|enorme|gigante|incrível)\b|\bfaz toda a diferença\b", _I),
    "palavra_de_ia": re.compile(  # 12
        r"\b(?:crucia(?:l|is)|jornada|potencializar|robust[oa]s?|significativ[oa]s?|fundamenta(?:l|is)|"
        r"mergulhar|ressignificar|acolher|valios[oa]s?|genuín[oa]s?)\b", _I),
    "abertura_terapeuta": re.compile(  # 2, 7 e regra 6 dos comentários
        r"(?:\A|[.!?\n]\s*)(?:parece que|entendo|imagino|faz (?:todo )?sentido|"
        r"dá para (?:ver|sentir)|dá pra (?:ver|sentir))\b", _I),
    "vale_mais_verbo": re.compile(  # 7: muleta frequente na leitura da linha de base
        r"\b(?:vale|cabe|convém) (?:a pena )?(?:também )?(?:\w+(?:ar|er|ir))\b", _I),
    "bastidor_do_app": re.compile(  # nomes internos que uma pessoa não diria
        r"\b(?:PKM|workers?|cards?|timeline|status|timeout|completed|base de conhecimento)\b", _I),
    "fora_do_portugues": re.compile(
        r"\b(?:the|and|was|your|with|please)\b(?:[^\n]*\b(?:the|and|was|your|with|please)\b){2}", _I),
    "travessao": re.compile(r"\s[—–]\s|\w—\w|\s--\s"),  # 8
    "formatacao": re.compile(  # 19, 20
        r"^#{1,4} |\*\*[^*\n]+\*\*|^\s*(?:[-*•]|\d+[.)]) \S", re.M),
}


def falas(texto):
    """Separa a resposta central das falas `**Persona:**`, sem o rótulo.

    A linha `---` só separa balões na sonda, então não conta como texto.
    """
    texto = re.sub(r"^\s*---\s*$", "", texto, flags=re.M)
    return [p.strip() for p in ROTULO.split(texto) if p.strip()]


def marcas(fala):
    """Marcas encontradas em uma fala, ignorando citações e código."""
    limpo = CITACAO.sub("§", fala)
    return {n for n, r in MARCAS.items() if r.search(limpo)}


def repeticao(fala, anterior):
    """Parte das palavras de conteúdo de [fala] que já estava em [anterior]."""
    def raizes(t):
        return {p[:5] for p in re.findall(r"\w{4,}", t.lower())}
    a = raizes(fala)
    return len(a & raizes(anterior)) / len(a) if a else 0


def resumo(respostas):
    todas = [(r["id"], f) for r in respostas for f in falas(r["resposta"])]
    contagem = collections.Counter()
    atencao, perguntas, frases = [], 0, 0
    aberturas = collections.defaultdict(set)
    for id_, f in todas:
        m = marcas(f)
        contagem.update(m)
        if len(m) >= 2:
            atencao.append((id_, sorted(m)))
        perguntas += f.rstrip(" *_)”\"").endswith("?")
        frases += len(re.findall(r"[.!?…]+(?=\s|\Z)", f)) or 1
        palavras = re.findall(r"\w+", f.lower())[:2]
        aberturas[" ".join(palavras)].add(id_)
    n = len(todas)
    ecos = [repeticao(p[1], p[0]) for p in (falas(r["resposta"]) for r in respostas) if len(p) == 2]
    return {
        "respostas": len(respostas),
        "falas": n,
        "marcas": {k: contagem[k] for k in MARCAS},
        "falas_com_2_ou_mais": len(atencao),
        "atencao": atencao,
        # Quanto a persona repete a resposta central que veio logo antes.
        "persona_repete_central_pct": round(100 * sum(ecos) / len(ecos)) if ecos else 0,
        "terminam_em_pergunta": perguntas,
        "frases_por_fala": round(frases / n, 1) if n else 0,
        "caracteres_por_fala": round(sum(len(f) for _, f in todas) / n) if n else 0,
        # Mesma abertura em três ou mais situações diferentes.
        "aberturas_repetidas": {k: len(v) for k, v in aberturas.items() if len(v) >= 3},
    }


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    a = argparse.ArgumentParser()
    a.add_argument("arquivo")
    a.add_argument("--detalhes", action="store_true")
    a = a.parse_args()
    with open(a.arquivo, encoding="utf-8") as f:
        respostas = [json.loads(linha) for linha in f if linha.strip()]
    r = resumo(respostas)
    if not a.detalhes:
        r.pop("atencao")
    print(json.dumps(r, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
