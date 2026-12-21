#!/usr/bin/env python3
"""Monitor MQTT da sala da placa (F17-07), só com a biblioteca padrão.

Mostra, para cada mensagem: horário do PC (ms), tópico com a sala mascarada,
tamanho, retida ou não e se o conteúdo é um envelope cifrado. Nunca imprime o
conteúdo, a sala, o usuário nem a senha. As credenciais são digitadas pelo
dono (getpass) e não ficam em disco.

Uso:  python -I tools/mqtt_monitor/monitor.py [--log arquivo.csv]
"""

import argparse
import base64
import datetime as dt
import getpass
import hashlib
import json
import os
import socket
import ssl
import sys
import time

KEEPALIVE = 30
ENVELOPE_FROM = {"celular", "placa", "lumen"}


def enc_str(s: bytes) -> bytes:
    return len(s).to_bytes(2, "big") + s


def enc_len(n: int) -> bytes:
    out = bytearray()
    while True:
        b = n % 128
        n //= 128
        out.append(b | (0x80 if n else 0))
        if not n:
            return bytes(out)


def packet(kind: int, body: bytes) -> bytes:
    return bytes([kind]) + enc_len(len(body)) + body


def recv_exact(sock, n: int) -> bytes:
    buf = b""
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            raise ConnectionError("broker fechou a conexão")
        buf += chunk
    return buf


def read_packet(sock):
    first = recv_exact(sock, 1)[0]
    mult, length = 1, 0
    while True:
        b = recv_exact(sock, 1)[0]
        length += (b & 0x7F) * mult
        if not b & 0x80:
            break
        mult *= 128
    return first, recv_exact(sock, length) if length else b""


def mask_topic(topic: str) -> str:
    parts = topic.split("/")
    if len(parts) >= 2 and parts[0] == "sm":
        parts[1] = "*"
    if len(parts) >= 4 and parts[2] == "tarefas":
        parts[3] = "#" + hashlib.sha256(parts[3].encode()).hexdigest()[:6]
    return "/".join(parts)


def classify(topic: str, payload: bytes, secrets) -> str:
    for s in secrets:
        if s and s in payload:
            return "SEGREDO_NO_PAYLOAD"
    parts = topic.split("/")
    suffix = "/".join(parts[2:]) if len(parts) > 2 else topic
    if not payload:
        return "vazio"
    if suffix.startswith("presenca/"):
        return "presenca=" + payload.decode(errors="replace") if payload in (b"0", b"1") else "PRESENCA_ESTRANHA"
    try:
        env = json.loads(payload)
        ok = (
            isinstance(env, dict)
            and env.get("v") == 1
            and env.get("from") in ENVELOPE_FROM
            and set(env) == {"v", "from", "iv", "ct", "tag"}
            and len(base64.b64decode(env["iv"], validate=True)) == 12
            and len(base64.b64decode(env["tag"], validate=True)) == 16
            and isinstance(env["ct"], str)
        )
    except Exception:
        ok = False
    if ok:
        return "cifrado from=" + env["from"]
    return "NAO_CIFRADO"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--log", help="CSV de saída (sem conteúdo nem segredo)")
    args = ap.parse_args()

    host = getpass.getpass("Host do broker (não aparece): ").strip()
    port = int(getpass.getpass("Porta [8883]: ").strip() or "8883")
    user = getpass.getpass("Usuário (não aparece): ").strip()
    pwd = getpass.getpass("Senha (não aparece): ")
    room = getpass.getpass("Sala (Enter para tentar sm/+/#; não aparece): ").strip()
    flt = f"sm/{room}/#" if room else "sm/+/#"
    secrets = [x.encode() for x in (pwd, user) if len(x) >= 4]

    ctx = ssl.create_default_context()
    raw = socket.create_connection((host, port), timeout=15)
    sock = ctx.wrap_socket(raw, server_hostname=host)
    cid = "monitor-" + os.urandom(4).hex()
    body = enc_str(b"MQTT") + bytes([4, 0xC2]) + KEEPALIVE.to_bytes(2, "big")
    body += enc_str(cid.encode()) + enc_str(user.encode()) + enc_str(pwd.encode())
    sock.sendall(packet(0x10, body))
    kind, data = read_packet(sock)
    if kind >> 4 != 2 or data[1] != 0:
        print(f"CONNACK recusado: código {data[1] if len(data) > 1 else '?'}")
        return 1
    sock.sendall(packet(0x82, (1).to_bytes(2, "big") + enc_str(flt.encode()) + b"\x01"))
    print(f"conectado como {cid}; assinando {'sm/<sala>/#' if room else 'sm/+/#'}")

    log = open(args.log, "a", encoding="utf-8") if args.log else None
    if log and log.tell() == 0:
        log.write("epoch_ms,hora,topico,bytes,retida,classe\n")
    sock.settimeout(1.0)
    last_tx = time.monotonic()
    counts = {}
    try:
        while True:
            if time.monotonic() - last_tx > KEEPALIVE / 2:
                sock.sendall(b"\xc0\x00")
                last_tx = time.monotonic()
            try:
                first, data = read_packet(sock)
            except (socket.timeout, TimeoutError):
                continue
            kind = first >> 4
            if kind == 9:
                codes = list(data[2:])
                print("SUBACK", codes, "(128 = negado pela ACL)")
                if 0x80 in codes:
                    return 2
                continue
            if kind != 3:
                continue
            qos, retain = (first >> 1) & 3, bool(first & 1)
            tlen = int.from_bytes(data[:2], "big")
            topic = data[2 : 2 + tlen].decode(errors="replace")
            pos = 2 + tlen
            if qos:
                pid = data[pos : pos + 2]
                pos += 2
                sock.sendall(b"\x40\x02" + pid)
                last_tx = time.monotonic()
            payload = data[pos:]
            now = time.time()
            hora = dt.datetime.fromtimestamp(now).strftime("%H:%M:%S.%f")[:-3]
            cls = classify(topic, payload, secrets)
            mt = mask_topic(topic)
            counts[cls] = counts.get(cls, 0) + 1
            line = f"{hora} {'R' if retain else '-'} {mt:<34} {len(payload):>5} B  {cls}"
            print(line, flush=True)
            if log:
                log.write(f"{int(now * 1000)},{hora},{mt},{len(payload)},{int(retain)},{cls}\n")
                log.flush()
    except KeyboardInterrupt:
        pass
    finally:
        print("resumo:", counts)
        try:
            sock.sendall(b"\xe0\x00")
        except OSError:
            pass
        sock.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
