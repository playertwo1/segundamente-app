import contextlib
import io
import json
import re
import runpy
import tempfile
import unittest
from pathlib import Path

# Na descoberta da CI, `tools` é tests/tools; por isso carrega pelo caminho.
_prova = runpy.run_path(
    str(Path(__file__).resolve().parents[2] / "tools/f19_voz/prova_cega.py")
)
ErroProva = _prova["ErroProva"]
apurar_codigo = _prova["apurar_codigo"]
montar_prova = _prova["montar_prova"]
main = _prova["main"]
sortear = _prova["sortear"]
texto_apuracao = _prova["texto_apuracao"]

IDS = ["c01", "c02", "c03", "c04", "c05", "d01"]


def linha(id_, resposta, rodada=1, modelo="m1"):
    return {"id": id_, "rodada": rodada, "resposta": resposta, "modelo": modelo}


def gabarito_sintetico(n):
    pares = [{"id": f"p{i:02}", "A": "antes", "B": "depois"} for i in range(n)]
    return {"prova": "0a1b2c3d", "rodada": 1, "modelo": "m1", "semente": 1, "pares": pares}


def codigo_para(gabarito, preferidos):
    """Código que prefere o lado pedido em cada par; None é Tanto faz."""
    letras = "".join(
        "T" if lado is None else ("A" if par["A"] == lado else "B")
        for par, lado in zip(gabarito["pares"], preferidos)
    )
    return f"F19-{gabarito['prova']}-{letras}"


class ProvaCegaTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.pasta = Path(temp.name)

    def jsonl(self, nome, linhas):
        caminho = self.pasta / nome
        caminho.write_text(
            "".join(json.dumps(x, ensure_ascii=False) + "\n" for x in linhas), encoding="utf-8"
        )
        return str(caminho)

    def par(self, antes=None, depois=None):
        return (
            self.jsonl("antes.jsonl", antes or [linha(i, f"Texto um {i}") for i in IDS]),
            self.jsonl("depois.jsonl", depois or [linha(i, f"Texto dois {i}") for i in IDS]),
        )

    def test_sorteio_reproduzivel(self):
        primeiro = sortear(IDS, 5)
        self.assertEqual(primeiro, sortear(IDS, 5))
        self.assertNotEqual(primeiro, sortear(IDS, 6))
        self.assertEqual(sorted(i for i, _ in primeiro), IDS)
        for _, lados in primeiro:
            self.assertEqual(sorted(lados), ["antes", "depois"])
        antes, depois = self.par()
        self.assertEqual(
            montar_prova(antes, depois, semente=5), montar_prova(antes, depois, semente=5)
        )

    def test_sorteio_mistura_os_lados(self):
        lados = {lado_a for _, (lado_a, _) in sortear([str(i) for i in range(30)], 1)}
        self.assertEqual(lados, {"antes", "depois"})

    def test_html_mostra_o_que_o_gabarito_diz_sem_revelar(self):
        pagina, gabarito = montar_prova(*self.par(), semente=3)
        secoes = pagina.split('<section class="situacao"')[1:]
        self.assertEqual(len(secoes), len(IDS))
        for par, secao in zip(gabarito["pares"], secoes):
            a, b = secao.split('data-opcao="B"')
            nome = {"antes": "um", "depois": "dois"}
            self.assertIn(f"Texto {nome[par['A']]} {par['id']}<", a.split('data-opcao="A"')[1])
            self.assertIn(f"Texto {nome[par['B']]} {par['id']}<", b)
        for vazamento in ("antes", "depois", "gabarito", "semente", "modelo", "claude", "<!--"):
            self.assertNotIn(vazamento, pagina.lower())

    def test_html_autocontido_e_adaptavel(self):
        pagina, gabarito = montar_prova(*self.par(), semente=3)
        self.assertIn('lang="pt-BR"', pagina)
        self.assertIn('name="viewport"', pagina)
        self.assertIn("prefers-color-scheme:dark", pagina)
        self.assertIn(f'data-prova="{gabarito["prova"]}"', pagina)
        self.assertIsNone(re.search(r"https?://|100vh|<link|\bsrc=", pagina))

    def test_escapa_conteudo(self):
        antes, depois = self.par(
            antes=[linha("c01", "<script>alert('x')</script>")],
            depois=[linha("c01", "**<img onerror=1>:** a & b")],
        )
        pagina, _ = montar_prova(antes, depois, semente=1)
        self.assertNotIn("<script>alert", pagina)
        self.assertNotIn("<img", pagina)
        self.assertIn("&lt;script&gt;alert(&#x27;x&#x27;)", pagina)
        self.assertIn('<span class="rotulo">&lt;img onerror=1&gt;</span> a &amp; b', pagina)

    def test_rotulo_da_persona_e_baloes(self):
        antes, depois = self.par(
            antes=[linha("c01", "Oi.\n\n**Amigo de bar:** E aí?")],
            depois=[linha("c01", "Puxa.\n\n---\n\nPode falar.")],
        )
        pagina, _ = montar_prova(antes, depois, semente=1)
        self.assertIn('<span class="rotulo">Amigo de bar</span> E aí?', pagina)
        self.assertNotIn("**", pagina)
        self.assertNotIn("---<", pagina)
        self.assertIn('<div class="balao"><p>Puxa.</p></div><div class="balao">', pagina)

    def test_aceita_situacoes_de_outro_corpus(self):
        corpus = _prova["ler_corpus"]()
        self.assertEqual(corpus["n01"]["superficie"], "comentario")
        self.assertIn("c01", corpus)

    def test_mostra_o_historico_da_situacao(self):
        antes, depois = self.par(antes=[linha("d05", "um")], depois=[linha("d05", "dois")])
        pagina, _ = montar_prova(antes, depois, semente=1)
        persona = pagina.index("E se ninguém quiser pagar por isso?")
        self.assertLess(persona, pagina.index("discordo. já testei"))

    def test_usa_a_rodada_pedida(self):
        antes, depois = self.par(
            antes=[linha("c01", "primeira um"), linha("c01", "segunda um", rodada=2)],
            depois=[linha("c01", "primeira dois"), linha("c01", "segunda dois", rodada=2)],
        )
        pagina, gabarito = montar_prova(antes, depois, rodada=2, semente=1)
        self.assertEqual(gabarito["rodada"], 2)
        self.assertIn("segunda um", pagina)
        self.assertNotIn("primeira um", pagina)
        self.assertNotIn("primeira dois", pagina)

    def test_ida_e_volta_pela_linha_de_comando(self):
        antes, depois = self.par()
        saida = self.pasta / "sub" / "prova.html"
        chave = self.pasta / "sub" / "gabarito.json"
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(main([
                "gerar", antes, depois, "--saida", str(saida),
                "--gabarito", str(chave), "--semente", "11",
            ]), 0)
        self.assertTrue(saida.read_text(encoding="utf-8").startswith("<!doctype html>"))
        gabarito = json.loads(chave.read_text(encoding="utf-8"))
        preferidos = ["depois", "depois", "antes", None, "depois", "antes"]
        codigo = codigo_para(gabarito, preferidos)

        r = apurar_codigo(codigo, gabarito)
        self.assertEqual(
            (r["depois"], r["antes"], r["tanto_faz"], r["preferencias"]), (3, 2, 1, 5)
        )
        self.assertEqual(r["percentual"], 60)
        self.assertFalse(r["atingiu"])
        ids = [p["id"] for p in gabarito["pares"]]
        self.assertEqual(r["antes_venceu"], [ids[2], ids[5]])

        texto = io.StringIO()
        with contextlib.redirect_stdout(texto):
            self.assertEqual(main(["apurar", codigo, "--gabarito", str(chave)]), 0)
        self.assertIn("Pares com preferência: 5 de 6", texto.getvalue())
        self.assertIn("60,0%", texto.getvalue())
        self.assertIn(f"Ids em que o antes venceu: {ids[2]}, {ids[5]}", texto.getvalue())

    def test_conta_dos_70(self):
        gabarito = gabarito_sintetico(10)
        sete = apurar_codigo(codigo_para(gabarito, ["depois"] * 7 + ["antes"] * 3), gabarito)
        self.assertTrue(sete["atingiu"])
        seis = apurar_codigo(
            codigo_para(gabarito, ["depois"] * 6 + ["antes"] * 3 + [None]), gabarito
        )
        self.assertEqual(seis["preferencias"], 9)
        self.assertFalse(seis["atingiu"])
        # Tanto faz sai da conta: 7 em 10 pares, mas 7 em 7 com preferência.
        so_depois = apurar_codigo(codigo_para(gabarito, ["depois"] * 7 + [None] * 3), gabarito)
        self.assertEqual(so_depois["percentual"], 100)

    def test_sem_preferencia_nao_apura(self):
        gabarito = gabarito_sintetico(3)
        r = apurar_codigo(codigo_para(gabarito, [None] * 3), gabarito)
        self.assertIsNone(r["percentual"])
        self.assertFalse(r["atingiu"])
        self.assertIn("Não dá para apurar", texto_apuracao(r))

    def test_codigo_recusado(self):
        gabarito = gabarito_sintetico(3)
        casos = {
            "": "inválido",
            "ABT": "inválido",
            "F19-0a1b2c3d-AB-": "inválido",
            "F19-0a1b2c3d-AB": "incompleto",
            "F19-0a1b2c3d-ABTA": "demais",
            "F19-ffffffff-ABT": "outra prova",
        }
        for codigo, mensagem in casos.items():
            with self.subTest(codigo), self.assertRaisesRegex(ErroProva, mensagem):
                apurar_codigo(codigo, gabarito)
        self.assertEqual(apurar_codigo(" f19-0A1B2C3D-abt \n", gabarito)["total"], 3)

    def test_codigo_nao_vale_para_outra_prova_gerada(self):
        antes, depois = self.par()
        _, um = montar_prova(antes, depois, semente=1)
        _, dois = montar_prova(antes, depois, semente=2)
        with self.assertRaisesRegex(ErroProva, "outra prova"):
            apurar_codigo(codigo_para(um, ["depois"] * len(IDS)), dois)

    def test_entrada_recusada(self):
        base = [linha("c01", "um"), linha("c02", "um")]
        casos = {
            "só em ANTES: c02": (base, [linha("c01", "dois")]),
            "só em DEPOIS: c03": (base, base + [linha("c03", "dois")]),
            "c01 repetido": (base + [linha("c01", "outra")], base),
            "modelos diferentes": (base, [linha("c01", "d", modelo="m2"), linha("c02", "d", modelo="m2")]),
            "zz9 não existe": ([linha("zz9", "um")], [linha("zz9", "dois")]),
            "nenhuma resposta": ([linha("c01", "um", rodada=2)], [linha("c01", "d", rodada=2)]),
        }
        for mensagem, (antes, depois) in casos.items():
            with self.subTest(mensagem), self.assertRaisesRegex(ErroProva, mensagem):
                montar_prova(*self.par(antes, depois))

    def test_erro_sai_limpo_na_linha_de_comando(self):
        erro = io.StringIO()
        with contextlib.redirect_stderr(erro):
            self.assertEqual(
                main(["apurar", "x", "--gabarito", str(self.pasta / "nao-existe.json")]), 1
            )
        self.assertTrue(erro.getvalue().startswith("erro: "))


if __name__ == "__main__":
    unittest.main()
