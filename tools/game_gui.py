#!/usr/bin/env python3
"""Простое окно tkinter для интерактивной игры на Verilog-процессоре."""

import argparse
import collections
import copy
import select
import shutil
import subprocess
import sys
import time
from pathlib import Path

try:
    import tkinter as tk
    from tkinter import messagebox
except ModuleNotFoundError:
    tk = None
    messagebox = None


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
        return copy.deepcopy(self.state)

    def move(self, name):
        code = MOVE_CODES.get(name)
        if code is None:
            raise ValueError(f"неизвестный ход: {name}")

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
        self._stop()
        return self.start()

    def close(self):
        self._stop()


class GameWindow:
    def __init__(self, root, simulator, state):
        self.root = root
        self.simulator = simulator
        self.state = state
        self.busy = False
        self.cells = []
        self.buttons = {}

        self.root.title("Крестики-нолики")
        self.root.resizable(False, False)
        self.root.protocol("WM_DELETE_WINDOW", self.on_close)

        self._build()
        self._bind_keys()
        self.render()

    def _build(self):
        main = tk.Frame(self.root, padx=12, pady=12)
        main.pack(fill="both", expand=True)

        board = tk.Frame(main)
        board.pack()

        for index in range(9):
            label = tk.Label(
                board,
                text="",
                width=4,
                height=2,
                font=("Arial", 48, "bold"),
                bg="#ffffff",
                fg="#000000",
                relief="solid",
                bd=2,
                highlightthickness=4,
                highlightbackground="#d9d9d9",
            )
            label.grid(row=index // 3, column=index % 3, padx=2, pady=2)
            self.cells.append(label)

        self.status_label = tk.Label(main, text="", font=("Arial", 16, "bold"), pady=8)
        self.status_label.pack()

        controls = tk.Frame(main)
        controls.pack(pady=(4, 8))

        def add_button(text, row, column, command):
            button = tk.Button(
                controls,
                text=text,
                width=5,
                height=2,
                font=("Arial", 14, "bold"),
                command=command,
                takefocus=0,
            )
            button.grid(row=row, column=column, padx=3, pady=3)
            return button

        self.buttons["up"] = add_button("↑", 0, 1, lambda: self.move("up"))
        self.buttons["left"] = add_button("←", 1, 0, lambda: self.move("left"))
        self.buttons["set"] = add_button("Set", 1, 1, lambda: self.move("set"))
        self.buttons["right"] = add_button("→", 1, 2, lambda: self.move("right"))
        self.buttons["down"] = add_button("↓", 2, 1, lambda: self.move("down"))

        actions = tk.Frame(main)
        actions.pack()

        self.buttons["reset"] = tk.Button(
            actions,
            text="Сброс игры",
            width=16,
            command=self.reset,
            takefocus=0,
        )
        self.buttons["reset"].grid(row=0, column=0, padx=4)

        self.buttons["restart"] = tk.Button(
            actions,
            text="Перезапустить симуляцию",
            width=24,
            command=self.restart,
            takefocus=0,
        )
        self.buttons["restart"].grid(row=0, column=1, padx=4)

        tk.Label(
            main,
            text="Стрелки — курсор, Enter/Space — Set, R — сброс",
            fg="#666666",
        ).pack(pady=(8, 0))

        self.debug_label = tk.Label(main, text="", font=("Courier", 10), fg="#555555")
        self.debug_label.pack(pady=(6, 0))

    def _bind_keys(self):
        def bind(sequence, action):
            self.root.bind(sequence, lambda event: self._key_action(action))

        bind("<Up>", lambda: self.move("up"))
        bind("<Down>", lambda: self.move("down"))
        bind("<Left>", lambda: self.move("left"))
        bind("<Right>", lambda: self.move("right"))
        bind("<Return>", lambda: self.move("set"))
        bind("<space>", lambda: self.move("set"))
        bind("<r>", self.reset)
        bind("<R>", self.reset)
        bind("<F5>", self.restart)

    def _key_action(self, action):
        action()
        return "break"

    def _run(self, action):
        if self.busy:
            return

        self.busy = True
        self._update_controls()
        try:
            self.state = action()
        except Exception as exc:
            messagebox.showerror("Ошибка", str(exc), parent=self.root)
        else:
            self.render()
        finally:
            self.busy = False
            self._update_controls()

    def move(self, name):
        if name != "set" and self.state["game_over"]:
            return
        self._run(lambda: self.simulator.move(name))

    def reset(self):
        self._run(lambda: self.simulator.move("reset"))

    def restart(self):
        self._run(self.simulator.restart)

    def render(self):
        state = self.state

        for index, label in enumerate(self.cells):
            cell = state["board"][index]
            if cell["x"]:
                text = "X"
                color = "#c62828"
            elif cell["o"]:
                text = "O"
                color = "#1565c0"
            else:
                text = ""
                color = "#000000"

            cursor = cell["cursor"]
            label.config(
                text=text,
                fg=color,
                bg="#fff6cc" if cursor and not text else "#ffffff",
                highlightbackground="#f0b400" if cursor else "#d9d9d9",
            )

        status_text, status_color = self._status_text(state)
        self.status_label.config(text=status_text, fg=status_color)
        self.debug_label.config(
            text=(
                f"X: 0x{state['x_mask']:03x}   "
                f"O: 0x{state['o_mask']:03x}   "
                f"cursor: 0x{state['cursor_mask']:03x}   "
                f"status: 0b{state['status']:04b}   "
                f"PC: {state['pc']}"
            )
        )

        self._update_controls()

    def _status_text(self, state):
        if state["result"] == "X":
            return "Победа X", "#c62828"
        if state["result"] == "O":
            return "Победа O", "#1565c0"
        if state["result"] == "draw":
            return "Ничья", "#e65100"
        if state["turn"]:
            color = "#c62828" if state["turn"] == "X" else "#1565c0"
            return f"Ход {state['turn']}", color
        return "Игра", "#333333"

    def _update_controls(self):
        over = bool(self.state and self.state["game_over"])

        for name in ("up", "down", "left", "right"):
            self.buttons[name].config(
                state="disabled" if self.busy or over else "normal"
            )

        for name in ("set", "reset", "restart"):
            self.buttons[name].config(
                state="disabled" if self.busy else "normal"
            )

    def on_close(self):
        self.simulator.close()
        self.root.destroy()


def main():
    root_dir = Path(__file__).resolve().parents[1]

    parser = argparse.ArgumentParser(description="Крестики-нолики на Verilog в окне")
    parser.add_argument("--sim-dir", default=str(root_dir / "sim"))
    parser.add_argument("--vvp", default=shutil.which("vvp") or "vvp")
    args = parser.parse_args()

    if tk is None:
        print(
            "tkinter не установлен. Установите python3-tk и повторите запуск.",
            file=sys.stderr,
        )
        return 1

    sim_dir = Path(args.sim_dir).resolve()
    vvp_file = sim_dir / "game_interactive.vvp"

    simulator = GameSimulator(sim_dir, args.vvp, vvp_file)
    try:
        state = simulator.start()
    except Exception as exc:
        simulator.close()
        print(f"Не удалось запустить симуляцию: {exc}", file=sys.stderr)
        return 1

    try:
        root = tk.Tk()
    except tk.TclError as exc:
        simulator.close()
        print(f"Не удалось открыть окно: {exc}", file=sys.stderr)
        return 1

    try:
        GameWindow(root, simulator, state)
        root.mainloop()
    finally:
        simulator.close()

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
