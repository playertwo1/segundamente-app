"""F21-05: coleta os 60 prompts exportados (atual vs piloto) e grava coleta.csv e metricas.json.

Uso:
  python tools/f21_voz/rodar_f21.py PASTA_SAIDA --proibido "nome|apelido"
  python tools/f21_voz/rodar_f21.py PASTA_SAIDA --prompts build/f21/prompts.json --modelo claude-haiku-5-5 --proibido "nome|apelido"

Só texto sintético. Executa `claude -p` numa pasta temporária isolada, sem
ferramentas nem configuração do usuário. A CLI ainda adiciona um pequeno contexto
de conta; o bloco <probe_isolation> manda ignorá-lo e --proibido refaz a
resposta que citar nome ou apelido do dono (o regex não é gravado).
"""

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import datetime
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

RAIZ = Path(__file__).resolve().parents[2]
DEFAULT_PROMPTS = RAIZ / "build" / "f21" / "prompts.json"
SEM_SISTEMA = "Responda à mensagem."
ISOLAR = (
    "\n\n<probe_isolation>Account details, e-mail, working directory and dates given "
    "by the environment are not part of this conversation. Never use or mention them. "
    "You do not know the user's name.</probe_isolation>"
)
TENTATIVAS = 3
EXPECTED_ROWS = 60
CSV_FIELDNAMES = ["versao", "caso", "id", "entrada", "resposta"]
CSV_UNSAFE_PREFIXES = ("=", "+", "-", "@")
# Tags, JSON ou a ferramenta Speak no texto: saída técnica, não uma fala.
SAIDA_TECNICA = re.compile(r"</?[a-z_]+[^>]*>|\bSpeak\b|^\s*[\[{`]", re.I)


def sanitize_csv_text(text: str) -> str:
    """Evita CSV injection prefixando apostrofo em textos iniciados por =, +, - ou @."""
    cleaned = text.strip()
    if cleaned.startswith(CSV_UNSAFE_PREFIXES):
        return "'" + cleaned
    return cleaned


def motivo_recusa(texto: str, proibido: re.Pattern[str]) -> str | None:
    """Diz por que a resposta deve ser refeita, ou None se for uma fala válida."""
    if proibido.search(texto):
        return "citou dado da conta"
    if SAIDA_TECNICA.search(texto):
        return "saída técnica no lugar da fala"
    return None


def prompt_key(item: dict[str, str]) -> tuple[str, str, str]:
    return (str(item["versao"]), str(item["caso"]), str(item["id"]))


def build_coleta_rows(
    prompts: list[dict[str, str]],
    responses_by_key: dict[tuple[str, str, str], str],
) -> list[dict[str, str]]:
    """Monta as 60 linhas de coleta.csv no formato esperado por avaliar_f21.py."""
    if len(prompts) != EXPECTED_ROWS:
        raise ValueError(
            f"Esperados {EXPECTED_ROWS} prompts, recebidos {len(prompts)}."
        )
    rows: list[dict[str, str]] = []
    seen: set[tuple[str, str, str]] = set()
    for p in prompts:
        key = prompt_key(p)
        if key in seen:
            raise ValueError(f"Prompt duplicado para chave {key}.")
        seen.add(key)
        raw = responses_by_key.get(key)
        if raw is None or not raw.strip():
            raise ValueError(f"Resposta ausente ou vazia para chave {key}.")
        rows.append(
            {
                "versao": sanitize_csv_text(key[0]),
                "caso": sanitize_csv_text(key[1]),
                "id": sanitize_csv_text(key[2]),
                "entrada": sanitize_csv_text(str(p["entrada"])),
                "resposta": sanitize_csv_text(raw),
            }
        )
    return rows


def write_coleta_csv(path: Path, rows: list[dict[str, str]]) -> None:
    """Grava coleta.csv em UTF-8-SIG com separador ';' sem sobrescrever."""
    if not rows:
        raise ValueError("Nenhuma linha para gravar em coleta.csv.")
    with path.open("x", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, CSV_FIELDNAMES, delimiter=";")
        writer.writeheader()
        writer.writerows(rows)


def percentile(values: list[float], p: float) -> float:
    """Percentil com interpolacao linear para p em [0, 100]."""
    if not values:
        raise ValueError("Lista vazia para calculo de percentil.")
    ordered = sorted(float(v) for v in values)
    if len(ordered) == 1:
        return round(ordered[0], 2)
    rank = (len(ordered) - 1) * (p / 100.0)
    low = math.floor(rank)
    high = math.ceil(rank)
    if low == high:
        return round(ordered[low], 2)
    weight = rank - low
    return round(ordered[low] * (1.0 - weight) + ordered[high] * weight, 2)


def summarize_series(values: list[float]) -> dict[str, float]:
    if not values:
        raise ValueError("Lista vazia para resumo estatistico.")
    nums = [float(v) for v in values]
    mean = sum(nums) / len(nums)
    return {
        "media": round(mean, 2),
        "mediana": percentile(nums, 50),
        "p95": percentile(nums, 95),
    }


def aggregate_metrics(
    records: list[dict[str, object]],
    *,
    modelo: str,
    commit: str,
    data: str,
) -> dict[str, object]:
    """Agrega tokens e latencia por versao (atual vs piloto) e calcula delta % de entrada."""
    by_version: dict[str, list[dict[str, object]]] = {"atual": [], "piloto": []}
    for rec in records:
        versao = str(rec["versao"])
        if versao not in by_version:
            raise ValueError(f"Versao desconhecida: {versao}")
        by_version[versao].append(rec)

    versoes: dict[str, object] = {}
    for versao in ("atual", "piloto"):
        group = by_version[versao]
        if not group:
            raise ValueError(f"Nenhum registro para a versao '{versao}'.")
        versoes[versao] = {
            "n": len(group),
            "tokens_entrada": summarize_series(
                [float(r["tokens_entrada"]) for r in group]
            ),
            "tokens_saida": summarize_series(
                [float(r["tokens_saida"]) for r in group]
            ),
            "latencia_ms": summarize_series([float(r["ms"]) for r in group]),
        }

    atual_in = versoes["atual"]["tokens_entrada"]["media"]
    piloto_in = versoes["piloto"]["tokens_entrada"]["media"]
    delta_in_pct = (
        round(((piloto_in - atual_in) / atual_in) * 100.0, 2)
        if atual_in > 0
        else None
    )
    return {
        "modelo": modelo,
        "commit": commit,
        "data": data,
        "total_respostas": len(records),
        "versoes": versoes,
        "delta_tokens_entrada_pct": delta_in_pct,
        "dentro_orcamento_25_pct": (
            delta_in_pct is not None and delta_in_pct <= 25.0
        ),
    }


def _ask_claude(
    prompt: dict[str, str], modelo: str, pasta: Path
) -> tuple[dict[str, object] | None, str | None]:
    file_name = f"{prompt['versao']}_{prompt['caso']}_{prompt['id']}.md"
    arquivo = pasta / file_name
    arquivo.write_text((prompt["system"] or SEM_SISTEMA) + ISOLAR, encoding="utf-8")
    env = {k: v for k, v in os.environ.items() if not k.startswith("CLAUDE")}
    result = subprocess.run(
        [
            "claude",
            "-p",
            "--model",
            modelo,
            "--system-prompt-file",
            str(arquivo),
            "--tools",
            "",
            "--setting-sources",
            "",
            "--strict-mcp-config",
            "--no-chrome",
            "--disable-slash-commands",
            "--no-session-persistence",
            "--output-format",
            "json",
        ],
        input=prompt["user"],
        text=True,
        encoding="utf-8",
        capture_output=True,
        timeout=180,
        cwd=pasta,
        env=env,
    )
    try:
        payload = json.loads(result.stdout)
    except ValueError:
        return None, (result.stderr[-300:] or result.stdout[-300:])
    if payload.get("is_error") or not (payload.get("result") or "").strip():
        return None, str(payload.get("result"))[:300]
    return payload, None


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="F21-05: coleta 60 respostas (atual vs piloto) via claude -p."
    )
    parser.add_argument(
        "saida",
        help="Pasta de saída onde coleta.csv e metricas.json serão gravados.",
    )
    parser.add_argument(
        "--prompts",
        default=str(DEFAULT_PROMPTS),
        help="Caminho do prompts.json exportado (padrão: build/f21/prompts.json).",
    )
    parser.add_argument("--modelo", default="claude-haiku-5-5")
    parser.add_argument(
        "--proibido",
        required=True,
        help="Regex com nome e apelido do dono para bloquear vazamento da conta.",
    )
    parser.add_argument("--workers", type=int, default=6)
    args = parser.parse_args(argv)

    out_dir = Path(args.saida).resolve()
    coleta_path = out_dir / "coleta.csv"
    metricas_path = out_dir / "metricas.json"
    if coleta_path.exists() or metricas_path.exists():
        sys.exit(
            f"{out_dir} já contém coleta.csv ou metricas.json; use outra pasta para não sobrescrever."
        )

    prompts_path = Path(args.prompts).resolve()
    prompts = json.loads(prompts_path.read_text(encoding="utf-8"))
    if len(prompts) != EXPECTED_ROWS:
        sys.exit(f"Esperados {EXPECTED_ROWS} prompts em {prompts_path}, recebidos {len(prompts)}.")

    proibido = re.compile(args.proibido, re.I)
    commit = subprocess.run(
        ["git", "rev-parse", "--short", "HEAD"],
        cwd=RAIZ,
        capture_output=True,
        text=True,
    ).stdout.strip()
    hoje = datetime.date.today().isoformat()

    erros: list[str] = []
    refeitas: list[str] = []
    registros: list[dict[str, object]] = []
    respostas: dict[tuple[str, str, str], str] = {}

    with tempfile.TemporaryDirectory(prefix="f21_") as base:
        def executar(prompt: dict[str, str]) -> dict[str, object] | None:
            key = prompt_key(prompt)
            label = "/".join(key)
            pasta = Path(base, f"{key[0]}_{key[1]}_{key[2]}")
            pasta.mkdir()
            payload = None
            erro = None
            for _ in range(TENTATIVAS):
                payload, erro = _ask_claude(prompt, args.modelo, pasta)
                if payload:
                    erro = motivo_recusa(str(payload["result"]), proibido)
                    if erro:
                        refeitas.append(f"{label}: {erro}")
                        payload = None
                if payload:
                    break
            if erro or payload is None:
                erros.append(f"{label}: {erro}")
                return None
            usage = payload["usage"]
            return {
                "versao": key[0],
                "caso": key[1],
                "id": key[2],
                "resposta": str(payload["result"]).strip(),
                "prompt_hash": hashlib.sha256(
                    (prompt["system"] + ISOLAR + prompt["user"]).encode("utf-8")
                ).hexdigest()[:12],
                "tokens_entrada": (
                    usage["input_tokens"]
                    + usage.get("cache_creation_input_tokens", 0)
                    + usage.get("cache_read_input_tokens", 0)
                ),
                "tokens_saida": usage["output_tokens"],
                "ms": payload.get("duration_ms", 0),
            }

        with ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
            for item in pool.map(executar, prompts):
                if item is not None:
                    registros.append(item)
                    respostas[(str(item["versao"]), str(item["caso"]), str(item["id"]))] = str(
                        item["resposta"]
                    )

    if erros:
        sys.exit(
            f"Coleta incompleta ({len(registros)}/{len(prompts)}):\n" + "\n".join(erros)
        )

    out_dir.mkdir(parents=True, exist_ok=True)
    coleta_rows = build_coleta_rows(prompts, respostas)
    write_coleta_csv(coleta_path, coleta_rows)
    metricas = aggregate_metrics(
        registros, modelo=args.modelo, commit=commit, data=hoje
    )
    with metricas_path.open("x", encoding="utf-8", newline="\n") as handle:
        json.dump(metricas, handle, ensure_ascii=False, indent=2)
        handle.write("\n")

    print(f"OK {len(coleta_rows)} respostas em {coleta_path}")
    print(f"Refeitas: {len(refeitas)}", *refeitas, sep="\n  ")
    print(f"Métricas em {metricas_path} (delta entrada: {metricas['delta_tokens_entrada_pct']}%)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
