#!/usr/bin/env python3
"""Lê as tarefas da placa pela USB (comando `!tasks`) sem imprimir títulos.

Mostra o total, quantas estão concluídas e, para cada filtro dado (um título
sintético de teste), quantas batem e o estado delas.

Uso:  python -I tools/mqtt_monitor/board_tasks.py [--port COM7] "F17-07 A" ...
"""

import argparse
import sys
import time

import serial


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", default="COM7")
    ap.add_argument("filters", nargs="*")
    args = ap.parse_args()

    ser = serial.Serial()
    ser.port, ser.baudrate, ser.timeout = args.port, 115200, 2
    ser.dtr, ser.rts = True, False  # não reinicia o ESP32-S3
    ser.open()
    ser.reset_input_buffer()
    ser.write(b"!tasks\n")
    ser.flush()
    tasks, footer = [], None
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        line = ser.readline().decode("utf-8", errors="replace").rstrip("\r\n")
        if line.startswith("!TASK "):
            parts = line.split(" ", 3)
            tasks.append((parts[2] == "1", parts[3] if len(parts) > 3 else ""))
        elif line.startswith("OK tasks"):
            footer = line
            break
    ser.close()
    if footer is None:
        print("sem resposta da placa")
        return 1
    print(f"{time.strftime('%H:%M:%S')} placa: {len(tasks)} tarefas, {sum(d for d, _ in tasks)} concluídas")
    for f in args.filters:
        hits = [d for d, title in tasks if f.lower() in title.lower()]
        states = ", ".join("concluída" if d else "aberta" for d in hits) or "-"
        print(f"  filtro {f!r}: {len(hits)} ({states})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
