"""F19-01: manda os prompts exportados ao modelo e grava as respostas em JSONL.

Uso: python tools/f19_voz/rodar.py SAIDA.jsonl [--modelo claude-haiku-5-5] [--rodadas 2]
Só texto sintético. Roda numa pasta vazia, sem ferramentas nem configuração do
usuário. A CLI ainda soma cerca de 1 mil tokens fixos, com dados da conta (e-mail
e data). O prompt manda ignorá-los e --proibido refaz a resposta que os citar; passe
ali seu nome e apelido. O valor não é gravado.
"""
import argparse
import datetime
import hashlib
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

RAIZ = pathlib.Path(__file__).resolve().parents[2]
SEM_SISTEMA = "Responda à mensagem."
ISOLAR = (
    "\n\n<probe_isolation>Account details, e-mail, working directory and dates given "
    "by the environment are not part of this conversation. Never use or mention them. "
    "You do not know the user's name.</probe_isolation>"
)
TENTATIVAS = 3


def perguntar(p, modelo, pasta):
    arquivo = pathlib.Path(pasta, p["id"] + ".md")
    arquivo.write_text((p["system"] or SEM_SISTEMA) + ISOLAR, encoding="utf-8")
    env = {k: v for k, v in os.environ.items() if not k.startswith("CLAUDE")}
    r = subprocess.run(
        ["claude", "-p", "--model", modelo, "--system-prompt-file", str(arquivo),
         "--tools", "", "--setting-sources", "", "--strict-mcp-config", "--no-chrome",
         "--disable-slash-commands", "--no-session-persistence", "--output-format", "json"],
        input=p["user"], text=True, encoding="utf-8", capture_output=True,
        timeout=180, cwd=pasta, env=env,
    )
    try:
        d = json.loads(r.stdout)
    except ValueError:
        return None, r.stderr[-300:] or r.stdout[-300:]
    if d.get("is_error") or not (d.get("result") or "").strip():
        return None, str(d.get("result"))[:300]
    return d, None


def main():
    a = argparse.ArgumentParser()
    a.add_argument("saida")
    a.add_argument("--modelo", default="claude-haiku-5-5")
    a.add_argument("--rodadas", type=int, default=2)
    a.add_argument("--proibido", required=True, help="regex com nome e apelido do dono")
    a = a.parse_args()
    proibido = re.compile(a.proibido, re.I)
    if pathlib.Path(a.saida).exists():
        sys.exit(f"{a.saida} já existe; use outro nome para não apagar uma medição.")

    prompts = json.loads((RAIZ / "build/f19/prompts.json").read_text(encoding="utf-8"))
    commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=RAIZ,
                            capture_output=True, text=True).stdout.strip()
    trabalhos = [(p, n) for n in range(1, a.rodadas + 1) for p in prompts]
    erros = []
    with tempfile.TemporaryDirectory(prefix="f19_") as base:
        def um(t):
            p, n = t
            pasta = pathlib.Path(base, f"{p['id']}_{n}")
            pasta.mkdir()
            for _ in range(TENTATIVAS):
                d, erro = perguntar(p, a.modelo, pasta)
                if d and proibido.search(d["result"]):
                    d, erro = None, "citou dado da conta"
                if d:
                    break
            if erro:
                erros.append(f"{p['id']}/{n}: {erro}")
                return None
            u = d["usage"]
            return {
                "id": p["id"], "rodada": n, "resposta": d["result"].strip(),
                "modelo": a.modelo, "data": datetime.date.today().isoformat(),
                "commit": commit,
                "prompt": hashlib.sha256((p["system"] + ISOLAR + p["user"]).encode()).hexdigest()[:12],
                "tokens_entrada": u["input_tokens"] + u["cache_creation_input_tokens"]
                + u["cache_read_input_tokens"],
                "tokens_saida": u["output_tokens"], "ms": d.get("duration_ms"),
            }
        with ThreadPoolExecutor(8) as ex:
            linhas = [x for x in ex.map(um, trabalhos) if x]
    with open(a.saida, "w", encoding="utf-8", newline="\n") as f:
        for linha in linhas:
            f.write(json.dumps(linha, ensure_ascii=False) + "\n")
    print(f"{len(linhas)}/{len(trabalhos)} respostas em {a.saida}")
    if erros:
        sys.exit("\n".join(erros))


if __name__ == "__main__":
    main()
