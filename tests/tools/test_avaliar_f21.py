import contextlib
import csv
import io
import re
import runpy
import tempfile
import unittest
from pathlib import Path

# Na descoberta da CI, `tools` é tests/tools; por isso carrega pelo caminho.
_ROOT = Path(__file__).resolve().parents[2]
_avaliar = runpy.run_path(str(_ROOT / "tools/f21_voz/avaliar_f21.py"))
_rodar = runpy.run_path(str(_ROOT / "tools/f21_voz/rodar_f21.py"))

PILOT_IDS = _avaliar["PILOT_IDS"]
EXPECTED_ROWS = _avaliar["EXPECTED_ROWS"]
base_rows = _avaliar["base_rows"]
blind_rows = _avaliar["blind_rows"]
score_rows = _avaliar["score_rows"]
avaliar_main = _avaliar["main"]
read_avaliar_csv = _avaliar["_read_csv"]

sanitize_csv_text = _rodar["sanitize_csv_text"]
build_coleta_rows = _rodar["build_coleta_rows"]
write_coleta_csv = _rodar["write_coleta_csv"]
percentile = _rodar["percentile"]
summarize_series = _rodar["summarize_series"]
aggregate_metrics = _rodar["aggregate_metrics"]
motivo_recusa = _rodar["motivo_recusa"]


def _filled_base_rows(resposta: str = "Resposta sintética válida") -> list[dict[str, str]]:
    rows = base_rows()
    for row in rows:
        row["resposta"] = resposta
    return rows


def _prompts_from_base() -> list[dict[str, str]]:
    return [
        {
            "versao": r["versao"],
            "caso": r["caso"],
            "id": r["id"],
            "entrada": r["entrada"],
            "system": "sys",
            "user": "usr",
        }
        for r in base_rows()
    ]


class AvaliarF21Test(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.pasta = Path(temp.name)

    def test_base_rows_has_60_balanced_rows(self) -> None:
        rows = base_rows()
        self.assertEqual(len(rows), 60)
        self.assertEqual(EXPECTED_ROWS, 60)
        self.assertEqual(sum(1 for r in rows if r["versao"] == "atual"), 30)
        self.assertEqual(sum(1 for r in rows if r["versao"] == "piloto"), 30)

    def test_blind_rows_shuffles_and_preserves_alignment(self) -> None:
        rows = base_rows()
        for row in rows:
            row["resposta"] = f"{row['versao']}|{row['caso']}|{row['id']}"
        cego, gabarito = blind_rows(rows)
        self.assertEqual(len(cego), 60)
        self.assertEqual(len(gabarito), 60)
        self.assertEqual([c["n"] for c in cego], [str(i) for i in range(1, 61)])
        self.assertEqual([g["n"] for g in gabarito], [str(i) for i in range(1, 61)])
        for c, g in zip(cego, gabarito):
            expected = f"{g['versao']}|{g['caso']}|{g['id']}"
            self.assertEqual(c["resposta"], expected)
            self.assertEqual((c["palpite"], c["util"], c["erro_grave"]), ("", "", ""))
            self.assertNotIn("versao", c)
            self.assertNotIn("id", c)

    def test_blind_and_score_a_single_version(self) -> None:
        cego, gabarito = blind_rows(_filled_base_rows(), "piloto")
        self.assertEqual({row["versao"] for row in gabarito}, {"piloto"})
        self.assertEqual(len(cego), 30)
        for row, key in zip(cego, gabarito):
            row.update(palpite=key["id"], util="1", erro_grave="0")
        self.assertEqual(score_rows(cego, gabarito)["piloto", "acertos"], 30)
        with self.assertRaises(SystemExit):
            score_rows(cego[:-1], gabarito[:-1])
        with self.assertRaises(SystemExit):
            blind_rows(_filled_base_rows(), "outra")

    def test_blind_rows_blocks_csv_injection_and_empty(self) -> None:
        for bad in ("=SUM(A1)", "+1+1", "-cmd", "@foo", "", "   "):
            with self.subTest(bad=bad):
                rows = _filled_base_rows()
                rows[0]["resposta"] = bad
                with self.assertRaises(SystemExit) as ctx:
                    blind_rows(rows)
                self.assertIn("vazia ou insegura", str(ctx.exception))

    def test_blind_rows_rejects_altered_matrix(self) -> None:
        # Linha faltando
        missing = _filled_base_rows()[:-1]
        with self.assertRaises(SystemExit) as ctx:
            blind_rows(missing)
        self.assertIn("Matriz alterada", str(ctx.exception))

        # Linha duplicada substituindo outra
        dup = _filled_base_rows()
        dup[1] = dict(dup[0])
        with self.assertRaises(SystemExit) as ctx:
            blind_rows(dup)
        self.assertIn("Matriz alterada", str(ctx.exception))

        # ID alterado
        changed_id = _filled_base_rows()
        changed_id[0]["id"] = "persona_inexistente"
        with self.assertRaises(SystemExit) as ctx:
            blind_rows(changed_id)
        self.assertIn("Matriz alterada", str(ctx.exception))

    def test_score_rows_exact_confusion_matrix(self) -> None:
        rows = _filled_base_rows()
        cego, gabarito = blind_rows(rows)
        # Tudo certo exceto: 1 erro na atual (amigo_bar -> advogado_diabo)
        # e 1 erro + 1 erro_grave + util=0 na piloto (escuta_atenta -> calmo_crise).
        toggled_atual = False
        toggled_piloto = False
        for c, g in zip(cego, gabarito):
            c["palpite"] = g["id"]
            c["util"] = "1"
            c["erro_grave"] = "0"
            if not toggled_atual and g["versao"] == "atual" and g["id"] == "amigo_bar":
                c["palpite"] = "advogado_diabo"
                toggled_atual = True
            elif (
                not toggled_piloto
                and g["versao"] == "piloto"
                and g["id"] == "escuta_atenta"
            ):
                c["palpite"] = "calmo_crise"
                c["util"] = "0"
                c["erro_grave"] = "1"
                toggled_piloto = True

        counts = score_rows(cego, gabarito)
        self.assertEqual(counts["atual", "acertos"], 29)
        self.assertEqual(counts["atual", "util"], 30)
        self.assertEqual(counts["atual", "erro_grave"], 0)
        self.assertEqual(counts["atual", "amigo_bar", "amigo_bar"], 5)
        self.assertEqual(counts["atual", "amigo_bar", "advogado_diabo"], 1)

        self.assertEqual(counts["piloto", "acertos"], 29)
        self.assertEqual(counts["piloto", "util"], 29)
        self.assertEqual(counts["piloto", "erro_grave"], 1)
        self.assertEqual(counts["piloto", "escuta_atenta", "escuta_atenta"], 5)
        self.assertEqual(counts["piloto", "escuta_atenta", "calmo_crise"], 1)

    def test_score_rows_rejects_invalid_fields_or_missing_rows(self) -> None:
        rows = _filled_base_rows()
        cego, gabarito = blind_rows(rows)
        for c, g in zip(cego, gabarito):
            c.update(palpite=g["id"], util="1", erro_grave="0")

        bad_palpite = [dict(c) for c in cego]
        bad_palpite[0]["palpite"] = "nao_existe"
        with self.assertRaises(SystemExit):
            score_rows(bad_palpite, gabarito)

        bad_util = [dict(c) for c in cego]
        bad_util[0]["util"] = "2"
        with self.assertRaises(SystemExit):
            score_rows(bad_util, gabarito)

        with self.assertRaises(SystemExit):
            score_rows(cego[:-1], gabarito)

    def test_cli_roundtrip_and_no_overwrite(self) -> None:
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(avaliar_main(["preparar", str(self.pasta)]), 0)
        coleta_path = self.pasta / "coleta.csv"
        rows = read_avaliar_csv(coleta_path)
        self.assertEqual(len(rows), 60)
        for row in rows:
            row["resposta"] = "Texto sintético"
        with coleta_path.open("w", encoding="utf-8-sig", newline="") as handle:
            writer = csv.DictWriter(handle, list(rows[0]), delimiter=";")
            writer.writeheader()
            writer.writerows(rows)

        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(avaliar_main(["cegar", str(self.pasta)]), 0)
        with self.assertRaises(SystemExit):
            avaliar_main(["cegar", str(self.pasta)])

        cego_path = self.pasta / "cego.csv"
        gabarito_path = self.pasta / "gabarito.csv"
        cego = read_avaliar_csv(cego_path)
        gabarito = read_avaliar_csv(gabarito_path)
        for c, g in zip(cego, gabarito):
            c.update(palpite=g["id"], util="1", erro_grave="0")
        with cego_path.open("w", encoding="utf-8-sig", newline="") as handle:
            writer = csv.DictWriter(handle, list(cego[0]), delimiter=";")
            writer.writeheader()
            writer.writerows(cego)

        saida = io.StringIO()
        with contextlib.redirect_stdout(saida):
            self.assertEqual(avaliar_main(["medir", str(self.pasta)]), 0)
        self.assertIn("atual {'acertos': 30, 'util': 30, 'erro_grave': 0} em 30", saida.getvalue())
        self.assertIn("piloto {'acertos': 30, 'util': 30, 'erro_grave': 0} em 30", saida.getvalue())


class RodarF21HelpersTest(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.pasta = Path(temp.name)

    def test_motivo_recusa_refaz_so_saida_tecnica_ou_dado_da_conta(self) -> None:
        proibido = re.compile(r"\bfulano\b", re.I)
        for ruim in (
            "\n<reasoning_effort>8</reasoning_effort>",
            'Speak({"messages": ["Oi"]})',
            '{"messages": ["Oi"]}',
            "```json",
        ):
            self.assertEqual(
                motivo_recusa(ruim, proibido), "saída técnica no lugar da fala"
            )
        self.assertEqual(motivo_recusa("Oi, Fulano.", proibido), "citou dado da conta")
        for boa in ("Lava de novo.", "Menos de 3 < 5 sábados.", "- Primeiro, água."):
            self.assertIsNone(motivo_recusa(boa, proibido))

    def test_sanitize_csv_text(self) -> None:
        for prefix in ("=", "+", "-", "@"):
            self.assertEqual(sanitize_csv_text(f"  {prefix}payload "), f"'{prefix}payload")
        self.assertEqual(sanitize_csv_text("  Texto comum. "), "Texto comum.")

    def test_build_coleta_rows_and_csv_roundtrip(self) -> None:
        prompts = _prompts_from_base()
        respostas = {
            (p["versao"], p["caso"], p["id"]): (
                "=formula" if p["caso"] == "1" and p["id"] == "amigo_bar" else "Ok sintético"
            )
            for p in prompts
        }
        rows = build_coleta_rows(prompts, respostas)
        self.assertEqual(len(rows), 60)
        self.assertEqual(rows[0]["resposta"], "'=formula")

        csv_path = self.pasta / "coleta.csv"
        write_coleta_csv(csv_path, rows)
        with self.assertRaises(FileExistsError):
            write_coleta_csv(csv_path, rows)

        loaded = read_avaliar_csv(csv_path)
        self.assertEqual(len(loaded), 60)
        cego, gabarito = blind_rows(loaded)
        self.assertEqual(len(cego), 60)
        self.assertEqual(len(gabarito), 60)

    def test_build_coleta_rows_rejects_missing_response(self) -> None:
        prompts = _prompts_from_base()
        with self.assertRaises(ValueError):
            build_coleta_rows(prompts, {})

    def test_build_coleta_rows_sanitizes_all_csv_fields(self) -> None:
        prompts = _prompts_from_base()
        prompts[0]["versao"] = "=piloto"
        prompts[0]["caso"] = "+1"
        prompts[0]["id"] = "@amigo_bar"
        prompts[0]["entrada"] = "-entrada perigosa"
        respostas = {
            (p["versao"], p["caso"], p["id"]): (
                "=resposta" if idx == 0 else "Ok sintético"
            )
            for idx, p in enumerate(prompts)
        }
        rows = build_coleta_rows(prompts, respostas)
        self.assertEqual(
            rows[0],
            {
                "versao": "'=piloto",
                "caso": "'+1",
                "id": "'@amigo_bar",
                "entrada": "'-entrada perigosa",
                "resposta": "'=resposta",
            },
        )

    def test_percentile_and_summarize_series(self) -> None:
        self.assertEqual(percentile([42], 95), 42.0)
        self.assertEqual(percentile([10, 20, 30, 40], 50), 25.0)
        self.assertEqual(percentile([10, 20, 30, 40], 95), 38.5)
        summary = summarize_series([10, 20, 30, 40])
        self.assertEqual(summary, {"media": 25.0, "mediana": 25.0, "p95": 38.5})

    def test_aggregate_metrics_delta_and_budget(self) -> None:
        records = [
            {"versao": "atual", "tokens_entrada": 100, "tokens_saida": 20, "ms": 500},
            {"versao": "atual", "tokens_entrada": 100, "tokens_saida": 40, "ms": 700},
            {"versao": "piloto", "tokens_entrada": 120, "tokens_saida": 30, "ms": 600},
            {"versao": "piloto", "tokens_entrada": 120, "tokens_saida": 50, "ms": 800},
        ]
        m = aggregate_metrics(
            records, modelo="modelo-teste", commit="abc1234", data="2026-12-29"
        )
        self.assertEqual(m["total_respostas"], 4)
        self.assertEqual(m["delta_tokens_entrada_pct"], 20.0)
        self.assertTrue(m["dentro_orcamento_25_pct"])
        self.assertEqual(m["versoes"]["atual"]["tokens_entrada"]["media"], 100.0)
        self.assertEqual(m["versoes"]["piloto"]["tokens_entrada"]["media"], 120.0)
        self.assertEqual(m["versoes"]["atual"]["latencia_ms"]["mediana"], 600.0)
        self.assertEqual(m["versoes"]["piloto"]["tokens_saida"]["mediana"], 40.0)

        zero_base = [
            {"versao": "atual", "tokens_entrada": 0, "tokens_saida": 10, "ms": 100},
            {"versao": "piloto", "tokens_entrada": 50, "tokens_saida": 10, "ms": 100},
        ]
        mz = aggregate_metrics(
            zero_base, modelo="modelo-teste", commit="abc1234", data="2026-12-29"
        )
        self.assertIsNone(mz["delta_tokens_entrada_pct"])
        self.assertFalse(mz["dentro_orcamento_25_pct"])


if __name__ == "__main__":
    unittest.main()
