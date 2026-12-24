import runpy
from pathlib import Path
import unittest

# Na descoberta da CI, `tools` é tests/tools; por isso carrega pelo caminho.
_contador = runpy.run_path(
    str(Path(__file__).resolve().parents[2] / "tools/f19_voz/contar_vicios.py")
)
falas = _contador["falas"]
marcas = _contador["marcas"]
repeticao = _contador["repeticao"]
resumo = _contador["resumo"]


class ContarViciosTest(unittest.TestCase):
    def test_marca_vicios(self):
        casos = {
            "abertura_ensaiada": "Ótima pergunta! Carência é um prazo.",
            "oferta_padrao": "Salvei. Se quiser, posso organizar por data.",
            "nao_so_x": "Não é só um treino, é uma mudança de vida.",
            "frase_de_efeito": "Você foi lá. No fim das contas, é isso.",
            "significado_inflado": "Correr 5 km é um marco.",
            "palavra_de_ia": "Isso faz parte da sua jornada.",
            "abertura_terapeuta": "Parece que o dia pesou.",
            "vale_mais_verbo": "Vale notar que choveu.",
            "bastidor_do_app": "Salvei no PKM.",
            "fora_do_portugues": "The card did not save and the note was lost with it.",
            "travessao": "O pão cresceu — finalmente.",
            "formatacao": "**Resumo:** feito\n- item",
        }
        for marca, texto in casos.items():
            with self.subTest(marca):
                self.assertIn(marca, marcas(texto))

    def test_nao_marca_fala_normal(self):
        for texto in (
            "Não perdemos o backup, perdemos a chave.",
            "A chave estava no fundo da gaveta.",
            "Fica entre 20–25 °C, das 8–10 h.",
            "Anotei. A consulta ficou para sexta, mas falta o horário.",
            "O bilhete dizia “não é só isso — é sobre família”.",
            "Uma hora de fila pro guichê do lado. Clássico.",
            "O ingresso vale vinte reais.",
            "Que dia foi esse, hein.",
            "Guarda-chuva e pé-de-moleque.",
        ):
            with self.subTest(texto):
                self.assertEqual(marcas(texto), set())

    def test_separa_persona_sem_contar_o_rotulo(self):
        partes = falas("Anotei.\n\n**Amigo de bar:** Aí sim.")
        self.assertEqual(partes, ["Anotei.", "Aí sim."])
        self.assertEqual(marcas(partes[1]), set())

    def test_separador_de_balao_nao_conta(self):
        self.assertEqual(falas("Quer contar?\n---"), ["Quer contar?"])

    def test_repeticao(self):
        self.assertEqual(repeticao("salvei farmácia", "Farmácia, salvei hoje"), 1)
        self.assertEqual(repeticao("salvei farmácia", "outra coisa"), 0)

    def test_resumo(self):
        r = resumo([
            {"id": "a", "resposta": "Parece que pesou — muito. Quer contar?"},
            {"id": "b", "resposta": "Parece que deu certo."},
            {"id": "c", "resposta": "Parece que não."},
            {"id": "c", "resposta": "Anotei."},
        ])
        self.assertEqual(r["falas"], 4)
        self.assertEqual(r["marcas"]["abertura_terapeuta"], 3)
        self.assertEqual(r["falas_com_2_ou_mais"], 1)
        self.assertEqual(r["terminam_em_pergunta"], 1)
        self.assertEqual(r["aberturas_repetidas"], {"parece que": 3})


if __name__ == "__main__":
    unittest.main()
