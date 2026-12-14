#!/usr/bin/env python3
"""HTTP-сервер для интерактивной игры на Verilog-процессоре."""

import argparse
import collections
import copy
import json
import select
import shutil
import signal
import subprocess
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


MOVE_CODES = {
    "up": 1,
    "down": 2,
    "left": 3,
    "right": 4,
    "set": 5,
    "reset": 6,
}


def parse_state(parts):
    seq = int(parts[1])
    x_mask = int(parts[2])
    o_mask = int(parts[3])
    cursor_mask = int(parts[4])
    status = int(parts[5])
    pc = int(parts[6])

    board = []
    for index in range(9):
        bit = 1 << index
        board.append(
            {
                "x": bool(x_mask & bit),
                "o": bool(o_mask & bit),
                "cursor": bool(cursor_mask & bit),
            }
        )

    x_count = x_mask.bit_count()
    o_count = o_mask.bit_count()
    if status & 0b0001:
        result = "X"
    elif status & 0b0010:
        result = "O"
    elif status & 0b0100:
        result = "draw"
    else:
        result = None

    if result is None:
        turn = "X" if x_count == o_count else "O"
    else:
        turn = None

    cursor_index = -1
    for index in range(9):
        if cursor_mask & (1 << index):
            cursor_index = index
            break

    return {
        "seq": seq,
        "x_mask": x_mask,
        "o_mask": o_mask,
        "cursor_mask": cursor_mask,
        "status": status,
        "pc": pc,
        "board": board,
        "cursor_index": cursor_index,
        "turn": turn,
        "result": result,
        "game_over": bool(status & 0b1000),
        "x_count": x_count,
        "o_count": o_count,
    }


class GameSimulator:
    def __init__(self, sim_dir, vvp_bin, vvp_file, timeout=3.0):
        self.sim_dir = Path(sim_dir)
        self.vvp_bin = vvp_bin
        self.vvp_file = Path(vvp_file)
        self.timeout = timeout
        self.lock = threading.Lock()
        self.proc = None
        self.next_seq = 1
        self.state = None
        self.tail = collections.deque(maxlen=20)

    def _spawn(self):
        if not self.vvp_file.exists():
            raise RuntimeError(f"не найден файл симуляции: {self.vvp_file}")
        self.tail.clear()
        self.proc = subprocess.Popen(
            [self.vvp_bin, str(self.vvp_file)],
            cwd=str(self.sim_dir),
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            bufsize=1,
        )

    def _stop(self):
        if self.proc is None:
            return

        try:
            if self.proc.stdin:
                self.proc.stdin.close()
        except OSError:
            pass

        if self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=1.0)
            except subprocess.TimeoutExpired:
                self.proc.kill()
                self.proc.wait(timeout=1.0)

        try:
            if self.proc.stdout:
                self.proc.stdout.close()
        except OSError:
            pass

        self.proc = None

    def _read_line(self, timeout):
        if self.proc is None or self.proc.stdout is None:
            raise RuntimeError("симуляция не запущена")

        ready, _, _ = select.select([self.proc.stdout], [], [], timeout)
        if not ready:
            return None

        line = self.proc.stdout.readline()
        if line == "":
            raise RuntimeError("симуляция vvp завершилась неожиданно")
        return line.strip()

    def _read_state(self, seq, timeout=None):
        limit = self.timeout if timeout is None else timeout
        deadline = time.monotonic() + limit

        while time.monotonic() < deadline:
            remaining = max(0.0, deadline - time.monotonic())
            line = self._read_line(min(remaining, 0.5))

            if line is None:
                if self.proc is not None and self.proc.poll() is not None:
                    raise RuntimeError("симуляция vvp завершилась неожиданно")
                continue

            if line.startswith("ERROR"):
                raise RuntimeError(line)

            if not line.startswith("STATE "):
                self.tail.append(line)
                continue

            parts = line.split()
            if len(parts) != 7:
                self.tail.append(line)
                continue

            try:
                state = parse_state(parts)
            except ValueError:
                self.tail.append(line)
                continue

            if state["seq"] == seq:
                return state

            self.tail.append(line)

        detail = " | ".join(self.tail)
        suffix = f": {detail}" if detail else ""
        raise RuntimeError(f"не дождались состояния {seq}{suffix}")

    def start(self):
        self._spawn()
        self.state = self._read_state(0, timeout=max(self.timeout, 5.0))
        self.next_seq = 1

    def current(self):
        with self.lock:
            if self.state is None:
                raise RuntimeError("симуляция не запущена")
            return copy.deepcopy(self.state)

    def move(self, name):
        code = MOVE_CODES.get(name)
        if code is None:
            raise ValueError(f"неизвестный ход: {name}")

        with self.lock:
            if self.state is None or self.proc is None or self.proc.stdin is None:
                raise RuntimeError("симуляция не запущена")

            seq = self.next_seq
            try:
                self.proc.stdin.write(f"{code}\n")
                self.proc.stdin.flush()
            except (BrokenPipeError, OSError) as exc:
                raise RuntimeError("не удалось отправить команду в vvp") from exc

            self.state = self._read_state(seq)
            self.next_seq = seq + 1
            return copy.deepcopy(self.state)

    def restart(self):
        with self.lock:
            self._stop()
            self._spawn()
            self.state = self._read_state(0, timeout=max(self.timeout, 5.0))
            self.next_seq = 1
            return copy.deepcopy(self.state)

    def close(self):
        with self.lock:
            self._stop()


class RequestHandler(BaseHTTPRequestHandler):
    simulator = None
    web_dir = None

    def log_message(self, fmt, *args):
        return

    def _send_bytes(self, data, content_type, status=200):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def _send_json(self, payload, status=200):
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self._send_bytes(data, "application/json; charset=utf-8", status)

    def _send_file(self, path, content_type):
        try:
            data = path.read_bytes()
        except OSError:
            self._send_json({"error": "file not found"}, 404)
            return
        self._send_bytes(data, content_type)

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            self._send_file(self.web_dir / "index.html", "text/html; charset=utf-8")
        elif self.path == "/app.js":
            self._send_file(self.web_dir / "app.js", "application/javascript; charset=utf-8")
        elif self.path == "/style.css":
            self._send_file(self.web_dir / "style.css", "text/css; charset=utf-8")
        elif self.path == "/api/state":
            try:
                self._send_json(self.simulator.current())
            except Exception as exc:
                self._send_json({"error": str(exc)}, 500)
        elif self.path == "/favicon.ico":
            self._send_bytes(b"", "image/x-icon", 204)
        else:
            self._send_json({"error": "not found"}, 404)

    def do_POST(self):
        if self.path not in ("/api/move", "/api/reset", "/api/restart"):
            self._send_json({"error": "not found"}, 404)
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            body = self.rfile.read(length) if length else b"{}"
            payload = json.loads(body.decode("utf-8") or "{}")

            if self.path == "/api/move":
                state = self.simulator.move(payload.get("move", ""))
            elif self.path == "/api/reset":
                state = self.simulator.move("reset")
            else:
                state = self.simulator.restart()

            self._send_json(state)
        except ValueError as exc:
            self._send_json({"error": str(exc)}, 400)
        except Exception as exc:
            self._send_json({"error": str(exc)}, 500)


def main():
    root = Path(__file__).resolve().parents[1]

    parser = argparse.ArgumentParser(description="Интерактивные крестики-нолики на Verilog")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--sim-dir", default=str(root / "sim"))
    parser.add_argument("--vvp", default=shutil.which("vvp") or "vvp")
    parser.add_argument("--no-browser", action="store_true")
    args = parser.parse_args()

    sim_dir = Path(args.sim_dir).resolve()
    web_dir = root / "web"
    vvp_file = sim_dir / "game_interactive.vvp"

    simulator = GameSimulator(sim_dir, args.vvp, vvp_file)
    try:
        simulator.start()
    except Exception:
        simulator.close()
        raise

    RequestHandler.simulator = simulator
    RequestHandler.web_dir = web_dir

    ThreadingHTTPServer.allow_reuse_address = True
    ThreadingHTTPServer.daemon_threads = True
    server = ThreadingHTTPServer((args.host, args.port), RequestHandler)
    url = f"http://{args.host}:{args.port}"

    def stop_server(signum, frame):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, stop_server)

    print(f"Game server: {url}")
    print("Ctrl+C для остановки")

    if not args.no_browser:
        threading.Timer(0.5, lambda: webbrowser.open(url)).start()

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        simulator.close()


if __name__ == "__main__":
    main()
