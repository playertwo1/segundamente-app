"""F21-05: Avaliador cego curto (60 falas = 6 casos x 5 vozes x 2 versoes).

Python 3.10+ — sem rede ou dependencias externas.
Adaptado de Segundamente-Personas-v1.zip (avaliar.py) conforme D-103 (D6).
"""

from __future__ import annotations

import collections
import csv
import os
from pathlib import Path
import random
import sys

PILOT_IDS = [
    "amigo_bar",
    "advogado_diabo",
    "escuta_atenta",
    "calmo_crise",
    "provocador_criativo",
]

# 6 casos ineditos de avaliacao (reservados — nao usar como exemplos de prompt).
CASOS = [
    "Estou animado com uma ideia, mas ela vai consumir meus sábados.",
    "Recebi uma crítica bem no dia em que achei que tinha acertado.",
    "Acho que vou apagar tudo e começar de novo.",
    "Terminei a primeira parte e já estou enjoando do resto.",
    "Tenho duas propostas boas e só posso aceitar uma.",
    "Acordei cheio de planos e passei a manhã arrumando a mesa.",
]

EXPECTED_ROWS = len(CASOS) * len(PILOT_IDS) * 2  # 60 linhas (30 por versao)


def _write_csv(path: Path, rows: list[dict[str, str]]) -> None:
    with path.open("x", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, list(rows[0]), delimiter=";")
        writer.writeheader()
        writer.writerows(rows)


def _read_csv(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle, delimiter=";"))


def _check(ok: bool, msg: str) -> None:
    if not ok:
        raise SystemExit(msg)


def base_rows() -> list[dict[str, str]]:
    return [
        {
            "versao": versao,
            "caso": str(caso_idx),
            "id": persona_id,
            "entrada": entrada,
            "resposta": "",
        }
        for versao in ("atual", "piloto")
        for caso_idx, entrada in enumerate(CASOS, 1)
        for persona_id in PILOT_IDS
    ]


def _row_key(row: dict[str, str]) -> tuple[str, str, str, str]:
    return (row["versao"], row["caso"], row["id"], row["entrada"])


def blind_rows(
    rows: list[dict[str, str]],
) -> tuple[list[dict[str, str]], list[dict[str, str]]]:
    _check(
        collections.Counter(map(_row_key, rows))
        == collections.Counter(map(_row_key, base_rows())),
        "Matriz alterada: esperadas exatamente 60 linhas (6 casos x 5 vozes x 2 versões).",
    )
    shuffled = list(rows)
    random.SystemRandom().shuffle(shuffled)
    cego: list[dict[str, str]] = []
    gabarito: list[dict[str, str]] = []
    for idx, row in enumerate(shuffled, 1):
        text = row["resposta"].strip()
        _check(
            bool(text) and not text.startswith(("=", "+", "-", "@")),
            f"Resposta vazia ou insegura para CSV na entrada {idx}. "
            "Use apóstrofo inicial para texto especial.",
        )
        cego.append(
            {
                "n": str(idx),
                "entrada": row["entrada"],
                "resposta": text,
                "palpite": "",
                "util": "",
                "erro_grave": "",
            }
        )
        gabarito.append(
            {
                "n": str(idx),
                "versao": row["versao"],
                "id": row["id"],
                "caso": row["caso"],
            }
        )
    return cego, gabarito


def score_rows(
    cego: list[dict[str, str]],
    gabarito: list[dict[str, str]],
) -> collections.Counter:
    lookup = {row["n"]: row for row in gabarito}
    _check(
        len(cego) == len(gabarito) == len(lookup) == EXPECTED_ROWS
        and {row["n"] for row in cego} == set(lookup),
        f"Linhas ausentes ou duplicadas (esperadas {EXPECTED_ROWS}).",
    )
    counts: collections.Counter = collections.Counter()
    for row in cego:
        key = lookup[row["n"]]
        versao = key["versao"]
        real_id = key["id"]
        palpite = row["palpite"].strip()
        _check(
            palpite in PILOT_IDS
            and row["util"].strip() in ("0", "1")
            and row["erro_grave"].strip() in ("0", "1"),
            f"Preencha corretamente a linha {row['n']} (palpite/util/erro_grave).",
        )
        counts[versao, "acertos"] += int(real_id == palpite)
        counts[versao, real_id, palpite] += 1
        counts[versao, "util"] += int(row["util"].strip())
        counts[versao, "erro_grave"] += int(row["erro_grave"].strip())
    return counts


def run_self_test() -> None:
    rows = base_rows()
    assert len(rows) == EXPECTED_ROWS == 60
    for row in rows:
        row["resposta"] = "Resposta sintética de verificação"
    cego, gabarito = blind_rows(rows)
    for row, key in zip(cego, gabarito):
        row.update(palpite=key["id"], util="1", erro_grave="0")
    cego[0]["palpite"] = next(p for p in PILOT_IDS if p != gabarito[0]["id"])
    counts = score_rows(cego, gabarito)
    assert counts["atual", "acertos"] + counts["piloto", "acertos"] == 59
    print(f"OK {len(rows)} linhas (6 casos x 5 vozes x 2 versões)")


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    cmd = args[0] if args else "ajuda"
    out_dir = Path(args[1]).resolve() if len(args) > 1 else Path.cwd()

    if cmd == "teste":
        run_self_test()
        return 0
    if cmd == "preparar":
        out_dir.mkdir(parents=True, exist_ok=True)
        _write_csv(out_dir / "coleta.csv", base_rows())
        print(f"Gerado: {out_dir / 'coleta.csv'} ({EXPECTED_ROWS} linhas)")
        return 0
    if cmd == "cegar":
        cego_path = out_dir / "cego.csv"
        gab_path = out_dir / "gabarito.csv"
        _check(
            not gab_path.exists() and not cego_path.exists(),
            "Use uma pasta limpa (cego.csv ou gabarito.csv já existe).",
        )
        cego, gabarito = blind_rows(_read_csv(out_dir / "coleta.csv"))
        _write_csv(gab_path, gabarito)
        _write_csv(cego_path, cego)
        print(f"Gerados: {cego_path} e {gab_path}")
        return 0
    if cmd == "medir":
        counts = score_rows(
            _read_csv(out_dir / "cego.csv"),
            _read_csv(out_dir / "gabarito.csv"),
        )
        per_version = EXPECTED_ROWS // 2
        for versao in ("atual", "piloto"):
            summary = {
                k: counts[versao, k] for k in ("acertos", "util", "erro_grave")
            }
            print(f"\n{versao} {summary} em {per_version}")
            print("real / palpites:", *PILOT_IDS)
            for real_id in PILOT_IDS:
                row_vals = [counts[versao, real_id, g] for g in PILOT_IDS]
                print(f"  {real_id:22s}", *row_vals)
        return 0

    print("Uso: python tools/f21_voz/avaliar_f21.py <teste|preparar|cegar|medir> [pasta]")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
