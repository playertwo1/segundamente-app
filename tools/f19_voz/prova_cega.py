"""F19-09: prova às cegas entre as respostas antes e depois da F19.

Uso:
  python tools/f19_voz/prova_cega.py gerar ANTES.jsonl DEPOIS.jsonl --saida build/f19/prova.html --gabarito build/f19/gabarito.json [--semente N] [--rodada 1]
  python tools/f19_voz/prova_cega.py apurar CODIGO --gabarito build/f19/gabarito.json

Só biblioteca padrão e nenhum modelo chamado. O gabarito (qual lado é A em cada
par) fica só no JSON. O HTML não traz nada que revele o lado: nem ordem, nem
atributo, nem comentário. O identificador da prova vem do conteúdo exibido, que
já está no HTML, então não revela nada a mais.
"""
import argparse
import hashlib
import html
import json
import pathlib
import random
import re
import secrets
import sys

PASTA = pathlib.Path(__file__).resolve().parent
LADOS = ("antes", "depois")
META = 70  # percentual mínimo para o depois, sobre os pares com preferência
SEPARADOR = re.compile(r"^[ \t]*---[ \t]*$", re.M)  # separa balões na sonda
ROTULO = re.compile(r"^\*\*([^*\n:]{1,60}):\*\*[ \t]*(.*)$")
SUPERFICIES = {
    "chat": "chat principal",
    "direta": "conversa direta",
    "comentario": "comentário",
    "diaria": "mensagem diária",
    "iniciativa": "iniciativa",
}


class ErroProva(Exception):
    """Entrada ou código que a prova não aceita."""


def esc(valor):
    return html.escape(str(valor), quote=True)


def _lista(itens):
    return ", ".join(sorted(itens)) if itens else "nenhum"


def ler_corpus():
    """Junta todos os corpus*.json da pasta; um id só pode existir em um deles."""
    corpus = {}
    for caminho in sorted(PASTA.glob("corpus*.json")):
        try:
            itens = json.loads(caminho.read_text(encoding="utf-8"))
        except (OSError, ValueError) as erro:
            raise ErroProva(f"não consegui ler {caminho.name}: {erro}")
        for item in itens:
            if item["id"] in corpus:
                raise ErroProva(f"id {item['id']} repetido em {caminho.name}")
            corpus[item["id"]] = item
    return corpus


def ler_respostas(caminho, nome):
    """Devolve {(id, rodada): resposta} e o conjunto de modelos do arquivo."""
    try:
        linhas = pathlib.Path(caminho).read_text(encoding="utf-8").split("\n")
    except (OSError, UnicodeError) as erro:
        raise ErroProva(f"não consegui ler o arquivo {nome}: {erro}")
    respostas, modelos = {}, set()
    for num, linha in enumerate(linhas, 1):
        if not linha.strip():
            continue
        try:
            dado = json.loads(linha)
        except ValueError:
            raise ErroProva(f"{nome}, linha {num}: não é JSON")
        if not isinstance(dado, dict):
            raise ErroProva(f"{nome}, linha {num}: esperava um objeto")
        id_, rodada = dado.get("id"), dado.get("rodada")
        texto, modelo = dado.get("resposta"), dado.get("modelo")
        if not isinstance(id_, str) or not id_:
            raise ErroProva(f"{nome}, linha {num}: falta o id")
        if not isinstance(rodada, int) or isinstance(rodada, bool):
            raise ErroProva(f"{nome}, linha {num}: rodada de {id_} não é número")
        if not isinstance(texto, str) or not texto.strip():
            raise ErroProva(f"{nome}: resposta vazia para {id_} na rodada {rodada}")
        if not isinstance(modelo, str) or not modelo:
            raise ErroProva(f"{nome}: falta o modelo em {id_} na rodada {rodada}")
        chave = (id_, rodada)
        if chave in respostas:
            raise ErroProva(f"{nome}: id {id_} repetido na rodada {rodada}")
        respostas[chave] = texto
        modelos.add(modelo)
    return respostas, modelos


def sortear(ids, semente):
    """Para cada id, sorteia qual resposta é A; depois embaralha a ordem dos pares."""
    rng = random.Random(semente)
    lados = {}
    for id_ in ids:
        lados[id_] = ("antes", "depois") if rng.random() < 0.5 else ("depois", "antes")
    ordem = list(ids)
    rng.shuffle(ordem)
    return [(id_, lados[id_]) for id_ in ordem]


def identificador(semente, rodada, pares):
    """Código da prova, a partir do que está exibido: [(id, texto A, texto B)] em ordem."""
    bruto = json.dumps(
        {"semente": semente, "rodada": rodada, "pares": [list(p) for p in pares]},
        ensure_ascii=False,
    )
    return hashlib.sha256(bruto.encode("utf-8")).hexdigest()[:8]


def montar_prova(antes_jsonl, depois_jsonl, rodada=1, semente=None):
    """Devolve (html, gabarito) da prova. Não grava nada."""
    if semente is None:
        semente = secrets.randbits(31)
    ra, ma = ler_respostas(antes_jsonl, "ANTES")
    rd, md = ler_respostas(depois_jsonl, "DEPOIS")
    if len(ma | md) > 1:
        raise ErroProva(f"modelos diferentes: ANTES usa {_lista(ma)}, DEPOIS usa {_lista(md)}")
    a = {i: t for (i, r), t in ra.items() if r == rodada}
    d = {i: t for (i, r), t in rd.items() if r == rodada}
    if not a and not d:
        raise ErroProva(f"nenhuma resposta na rodada {rodada}")
    so_antes = set(a) - set(d)
    so_depois = set(d) - set(a)
    if so_antes or so_depois:
        raise ErroProva(
            f"rodada {rodada} com id sem par: só em ANTES: {_lista(so_antes)}; "
            f"só em DEPOIS: {_lista(so_depois)}"
        )
    corpus = ler_corpus()
    ids = sorted(a)
    for id_ in ids:
        if id_ not in corpus:
            raise ErroProva(f"id {id_} não existe em nenhum corpus*.json")
    itens = []
    for id_, (lado_a, lado_b) in sortear(ids, semente):
        textos = {"antes": a[id_], "depois": d[id_]}
        itens.append({
            "id": id_,
            "lado_a": lado_a,
            "lado_b": lado_b,
            "a": textos[lado_a],
            "b": textos[lado_b],
            "corpus": corpus[id_],
        })
    prova = identificador(semente, rodada, [(i["id"], i["a"], i["b"]) for i in itens])
    gabarito = {
        "prova": prova,
        "rodada": rodada,
        "modelo": (ma | md).pop(),
        "semente": semente,
        "pares": [{"id": i["id"], "A": i["lado_a"], "B": i["lado_b"]} for i in itens],
    }
    return html_prova(itens, prova), gabarito


def _balao(parte):
    linhas = []
    for linha in parte.splitlines():
        linha = linha.strip()
        if not linha:
            continue
        m = ROTULO.match(linha)
        if m:
            nome, resto = m.group(1).strip(), m.group(2).strip()
            trecho = f" {esc(resto)}" if resto else ""
            linhas.append(f'<p><span class="rotulo">{esc(nome)}</span>{trecho}</p>')
        else:
            linhas.append(f"<p>{esc(linha)}</p>")
    return '<div class="balao">' + "".join(linhas) + "</div>"


def _opcao(letra, texto):
    baloes = "".join(_balao(p) for p in SEPARADOR.split(texto) if p.strip())
    return f'<div class="opcao" data-opcao="{letra}"><p class="letra">{letra}</p>{baloes}</div>'


def _fala(papel, texto):
    """Balão da situação: o que a persona ou o usuário já tinha dito."""
    classe, quem = ("fala-persona", "Persona") if papel == "persona" else ("fala-voce", "Você")
    return f'<div class="{classe}"><span class="quem">{quem}</span><p>{esc(texto)}</p></div>\n'


def _situacao(n, total, item):
    c = item["corpus"]
    conversa = "".join(_fala(papel, texto) for papel, texto in c.get("historico", []))
    conversa += _fala("usuario", c.get("mensagem", ""))
    superficie = SUPERFICIES.get(c.get("superficie", ""), c.get("superficie", ""))
    contexto = " · ".join(esc(x) for x in (superficie, c.get("tipo", "")) if x)
    return (
        f'<section class="situacao" hidden aria-labelledby="s{n}-titulo">\n'
        f'<h2 id="s{n}-titulo" tabindex="-1">Situação {n} de {total}</h2>\n'
        f'<p class="contexto">{contexto}</p>\n'
        + conversa
        + '<div class="opcoes">'
        + _opcao("A", item["a"])
        + _opcao("B", item["b"])
        + "</div>\n"
        '<div class="escolhas" role="group" aria-label="Qual parece mais com uma conversa?">'
        '<button type="button" data-escolha="A" aria-pressed="false">A</button>'
        '<button type="button" data-escolha="B" aria-pressed="false">B</button>'
        '<button type="button" data-escolha="T" aria-pressed="false">Tanto faz</button>'
        "</div>\n</section>\n"
    )


def html_prova(itens, prova):
    total = len(itens)
    situacoes = "".join(_situacao(n, total, it) for n, it in enumerate(itens, 1))
    inicio = INICIO.replace("__PROVA__", prova).replace("__TOTAL__", str(total))
    return inicio + situacoes + FIM


def ler_gabarito(caminho):
    try:
        dados = json.loads(pathlib.Path(caminho).read_text(encoding="utf-8"))
    except OSError as erro:
        raise ErroProva(f"não consegui ler o gabarito: {erro}")
    except ValueError:
        raise ErroProva("o gabarito não é JSON válido")
    if not isinstance(dados, dict) or not all(k in dados for k in ("prova", "rodada", "modelo", "pares")):
        raise ErroProva("o arquivo não é um gabarito da prova (faltam campos)")
    pares = dados["pares"]
    if not isinstance(pares, list) or not pares or any(
        not isinstance(p, dict)
        or not isinstance(p.get("id"), str)
        or (p.get("A"), p.get("B")) not in (LADOS, LADOS[::-1])
        for p in pares
    ):
        raise ErroProva("o gabarito tem pares inválidos")
    return dados


def apurar_codigo(codigo, gabarito):
    """Conta as escolhas de um código copiado da prova. Levanta ErroProva se não bater."""
    bruto = re.sub(r"\s+", "", codigo).upper()
    m = re.fullmatch(r"F19-([0-9A-F]{8})-([ABT]*)", bruto)
    if not m:
        raise ErroProva("código inválido: copie o código inteiro, no formato F19-xxxxxxxx-ABT…")
    prova = m.group(1).lower()
    if prova != gabarito["prova"]:
        raise ErroProva(
            f"código de outra prova ({prova}); este gabarito é da prova {gabarito['prova']}"
        )
    pares, letras = gabarito["pares"], m.group(2)
    if len(letras) < len(pares):
        raise ErroProva(f"código incompleto: tem {len(letras)} de {len(pares)} escolhas")
    if len(letras) > len(pares):
        raise ErroProva(f"código com escolhas demais: a prova tem {len(pares)} pares")
    depois = antes = tanto = 0
    antes_venceu = []
    for par, letra in zip(pares, letras):
        if letra == "T":
            tanto += 1
        elif par[letra] == "depois":
            depois += 1
        else:
            antes += 1
            antes_venceu.append(par["id"])
    preferencias = depois + antes
    return {
        "prova": gabarito["prova"],
        "modelo": gabarito["modelo"],
        "rodada": gabarito["rodada"],
        "total": len(pares),
        "depois": depois,
        "antes": antes,
        "tanto_faz": tanto,
        "preferencias": preferencias,
        "percentual": depois * 100 / preferencias if preferencias else None,
        "atingiu": preferencias > 0 and depois * 100 >= META * preferencias,
        "antes_venceu": antes_venceu,
    }


def texto_apuracao(r):
    cabeca = f"Prova {r['prova']} · modelo {r['modelo']} · rodada {r['rodada']} · {r['total']} pares"
    if not r["preferencias"]:
        return (
            cabeca
            + "\nNão dá para apurar: nenhum par tem preferência (todas as escolhas foram Tanto faz)."
        )
    pct = f"{r['percentual']:.1f}".replace(".", ",")
    return "\n".join([
        cabeca,
        f"Pares com preferência: {r['preferencias']} de {r['total']}",
        f"Preferiram o depois: {r['depois']}",
        f"Preferiram o antes: {r['antes']}",
        f"Tanto faz: {r['tanto_faz']}",
        f"Depois, sobre os pares com preferência: {pct}%",
        f"Meta (pelo menos {META}% para o depois): {'atingida' if r['atingiu'] else 'não atingida'}",
        "Ids em que o antes venceu: " + (", ".join(r["antes_venceu"]) or "nenhum"),
    ])


def escrever(caminho, texto):
    p = pathlib.Path(caminho)
    p.parent.mkdir(parents=True, exist_ok=True)
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        f.write(texto)


def cmd_gerar(args):
    pagina, gabarito = montar_prova(args.antes, args.depois, args.rodada, args.semente)
    escrever(args.saida, pagina)
    escrever(args.gabarito, json.dumps(gabarito, ensure_ascii=False, indent=2) + "\n")
    print(f"prova {gabarito['prova']}: {len(gabarito['pares'])} pares, semente {gabarito['semente']}")
    print(f"página: {args.saida}")
    print(f"gabarito: {args.gabarito} (só abra depois de escolher)")
    return 0


def cmd_apurar(args):
    print(texto_apuracao(apurar_codigo(args.codigo, ler_gabarito(args.gabarito))))
    return 0


def main(argv=None):
    p = argparse.ArgumentParser(description="Prova às cegas da F19-09 (não chama modelo).")
    sub = p.add_subparsers(dest="comando", required=True)
    g = sub.add_parser("gerar", help="gera a página HTML e o gabarito")
    g.add_argument("antes", help="JSONL com as respostas antes")
    g.add_argument("depois", help="JSONL com as respostas depois")
    g.add_argument("--saida", required=True, help="HTML da prova")
    g.add_argument("--gabarito", required=True, help="JSON com o lado de cada par")
    g.add_argument("--semente", type=int, help="semente do sorteio (padrão: aleatória)")
    g.add_argument("--rodada", type=int, default=1, help="rodada usada (padrão: 1)")
    g.set_defaults(executar=cmd_gerar)
    a = sub.add_parser("apurar", help="conta as escolhas de um código")
    a.add_argument("codigo", help="código copiado da página, F19-xxxxxxxx-ABT…")
    a.add_argument("--gabarito", required=True, help="JSON gerado junto com a página")
    a.set_defaults(executar=cmd_apurar)
    args = p.parse_args(argv)
    try:
        return args.executar(args)
    except ErroProva as erro:
        print(f"erro: {erro}", file=sys.stderr)
        return 1


INICIO = """<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>Prova às cegas · F19-09</title>
<style>
:root{color-scheme:light dark;--fundo:#f5f4f0;--texto:#1c1c1f;--secundario:#5b5b64;--balao:#ffffff;--borda:#d6d2c9;--voce:#dde9e3;--acento:#2e6b5a;--acento-texto:#ffffff;--foco:#b4531a}
@media (prefers-color-scheme:dark){:root{--fundo:#141519;--texto:#ececef;--secundario:#a4a4ae;--balao:#22242a;--borda:#3a3d46;--voce:#263a31;--acento:#5fb39a;--acento-texto:#0f2119;--foco:#f2a46e}}
*{box-sizing:border-box}
[hidden]{display:none!important}
body{margin:0;background:var(--fundo);color:var(--texto);font:16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
main{max-width:44rem;margin:0 auto;padding:14px 14px 32px}
h1{font-size:1.3rem;margin:0 0 6px}
h2{font-size:1.05rem;margin:0 0 4px}
h2:focus{outline:none}
p{margin:0}
.secundario,.contexto{color:var(--secundario);font-size:.9rem;margin:2px 0}
progress{width:100%;accent-color:var(--acento);margin:8px 0}
.situacao{margin-top:14px}
.fala-voce,.fala-persona{display:flex;flex-direction:column;align-items:flex-end;margin:10px 0}
.fala-persona{align-items:flex-start}
.fala-voce p,.fala-persona p{background:var(--voce);border-radius:18px 18px 4px 18px;padding:9px 14px;max-width:88%;overflow-wrap:anywhere;margin-top:2px}
.fala-persona p{background:var(--balao);border:1px solid var(--borda);border-radius:18px 18px 18px 4px}
.quem{font-size:.8rem;color:var(--secundario)}
.opcoes{display:grid;grid-template-columns:minmax(0,1fr);gap:12px}
@media (min-width:640px){.opcoes{grid-template-columns:minmax(0,1fr) minmax(0,1fr);align-items:start}}
.opcao{border:1px solid var(--borda);border-radius:14px;padding:10px;min-width:0}
.letra{font-weight:700;margin-bottom:6px}
.balao{background:var(--balao);border:1px solid var(--borda);border-radius:16px 16px 16px 4px;padding:9px 12px;margin-bottom:8px;overflow-wrap:anywhere}
.balao:last-child{margin-bottom:0}
.balao p+p{margin-top:6px}
.rotulo{font-weight:700}
.escolhas{display:flex;flex-wrap:wrap;gap:8px;margin-top:14px}
.escolhas button{flex:1 1 96px}
button{font:inherit;font-weight:600;min-height:48px;padding:8px 14px;border-radius:12px;border:1px solid var(--borda);background:var(--balao);color:var(--texto);cursor:pointer}
button[aria-pressed="true"]{background:var(--acento);border-color:var(--acento);color:var(--acento-texto)}
button:disabled{opacity:.45;cursor:default}
button:focus-visible,textarea:focus-visible{outline:3px solid var(--foco);outline-offset:2px}
.navegacao{display:flex;gap:8px;margin-top:16px}
.navegacao button{flex:1 1 0}
#resultado{margin-top:14px}
#resultado p{margin:6px 0}
textarea{width:100%;font:15px/1.4 ui-monospace,Consolas,monospace;padding:10px;border-radius:12px;border:1px solid var(--borda);background:var(--balao);color:var(--texto);resize:vertical}
#resultado button{margin-top:10px}
</style>
</head>
<body>
<main id="prova" data-prova="__PROVA__">
<header>
<h1>Prova às cegas</h1>
<p class="secundario" id="progresso-texto" aria-live="polite">0 de __TOTAL__ respondidas</p>
<progress id="progresso" max="__TOTAL__" value="0">0 de __TOTAL__</progress>
<p class="secundario">Escolha a resposta que parece mais com uma conversa. Dá para usar o teclado: a, b, t ou as setas.</p>
</header>
<noscript><p>Esta página precisa de JavaScript para mostrar as situações.</p></noscript>
<div id="situacoes">
"""

FIM = """</div>
<nav id="navegacao" class="navegacao" aria-label="Navegação entre situações">
<button type="button" id="voltar">Voltar</button>
<button type="button" id="proxima" disabled>Próxima</button>
</nav>
<section id="resultado" hidden>
<h2 tabindex="-1">Pronto</h2>
<p>Copie o código abaixo e mande de volta. Ele guarda só as suas escolhas.</p>
<textarea id="codigo" rows="2" readonly aria-label="Código das escolhas"></textarea>
<p class="secundario">Toque no campo para selecionar tudo.</p>
<button type="button" id="rever">Rever escolhas</button>
</section>
</main>
<script>
(function () {
  "use strict";
  var main = document.getElementById("prova");
  var secoes = Array.prototype.slice.call(document.querySelectorAll(".situacao"));
  var total = secoes.length;
  var chave = "f19-prova-" + main.getAttribute("data-prova");
  var escolhas = carregar();
  var atual = primeiraSemEscolha(0);
  var fim = atual < 0;
  if (fim) { atual = total - 1; }
  var progresso = document.getElementById("progresso");
  var progressoTexto = document.getElementById("progresso-texto");
  var navegacao = document.getElementById("navegacao");
  var resultado = document.getElementById("resultado");
  var codigo = document.getElementById("codigo");
  var voltar = document.getElementById("voltar");
  var proxima = document.getElementById("proxima");
  var rever = document.getElementById("rever");

  function carregar() {
    var lista = [];
    var bruto = null;
    var i;
    for (i = 0; i < total; i++) { lista.push("-"); }
    try { bruto = window.localStorage.getItem(chave); } catch (erro) { bruto = null; }
    if (typeof bruto === "string" && bruto.length === total) {
      for (i = 0; i < total; i++) {
        var c = bruto.charAt(i);
        if (c === "A" || c === "B" || c === "T") { lista[i] = c; }
      }
    }
    return lista;
  }
  function gravar() {
    try { window.localStorage.setItem(chave, escolhas.join("")); } catch (erro) { /* sem armazenamento: segue só na memória */ }
  }
  function primeiraSemEscolha(desde) {
    for (var i = desde; i < total; i++) { if (escolhas[i] === "-") { return i; } }
    return -1;
  }
  function respondidas() {
    var n = 0;
    for (var i = 0; i < total; i++) { if (escolhas[i] !== "-") { n++; } }
    return n;
  }
  function avancar() {
    if (atual + 1 < total) { atual += 1; return; }
    var f = primeiraSemEscolha(0);
    if (f < 0) { fim = true; } else { atual = f; }
  }
  function escolher(letra) {
    escolhas[atual] = letra;
    gravar();
    avancar();
    mostrar(true);
  }
  function voltarPasso() {
    if (fim) { fim = false; atual = total - 1; }
    else if (atual > 0) { atual -= 1; }
    mostrar(true);
  }
  function proximoPasso() {
    if (fim || escolhas[atual] === "-") { return; }
    avancar();
    mostrar(true);
  }
  function reverPasso() {
    fim = false;
    atual = 0;
    mostrar(true);
  }
  function mostrar(focar) {
    var i, j, botoes, letra;
    for (i = 0; i < total; i++) {
      secoes[i].hidden = fim || i !== atual;
      botoes = secoes[i].querySelectorAll("button[data-escolha]");
      for (j = 0; j < botoes.length; j++) {
        letra = botoes[j].getAttribute("data-escolha");
        botoes[j].setAttribute("aria-pressed", escolhas[i] === letra ? "true" : "false");
      }
    }
    var feitas = respondidas();
    progresso.value = feitas;
    progressoTexto.textContent = feitas === total
      ? "Todas as " + total + " respondidas"
      : feitas + " de " + total + " respondidas";
    resultado.hidden = !fim;
    navegacao.hidden = fim;
    voltar.disabled = !fim && atual === 0;
    proxima.disabled = escolhas[atual] === "-";
    if (fim) {
      codigo.value = "F19-" + main.getAttribute("data-prova") + "-" + escolhas.join("");
    }
    if (focar) {
      var alvo = fim ? resultado.querySelector("h2") : secoes[atual].querySelector("h2");
      if (alvo) { alvo.focus(); }
    }
  }

  main.addEventListener("click", function (evento) {
    var alvo = evento.target && evento.target.closest
      ? evento.target.closest("button[data-escolha]")
      : null;
    if (alvo && !fim) { escolher(alvo.getAttribute("data-escolha")); }
  });
  voltar.addEventListener("click", voltarPasso);
  proxima.addEventListener("click", proximoPasso);
  rever.addEventListener("click", reverPasso);
  codigo.addEventListener("focus", function () { codigo.select(); });
  codigo.addEventListener("click", function () { codigo.select(); });
  document.addEventListener("keydown", function (evento) {
    if (fim || evento.repeat || evento.altKey || evento.ctrlKey || evento.metaKey) { return; }
    var tecla = (evento.key || "").toLowerCase();
    if (tecla === "a" || tecla === "b" || tecla === "t") {
      evento.preventDefault();
      escolher(tecla.toUpperCase());
    } else if (evento.key === "ArrowLeft") {
      evento.preventDefault();
      voltarPasso();
    } else if (evento.key === "ArrowRight" && escolhas[atual] !== "-") {
      evento.preventDefault();
      proximoPasso();
    }
  });
  mostrar(false);
})();
</script>
</body>
</html>
"""


if __name__ == "__main__":
    sys.exit(main())
