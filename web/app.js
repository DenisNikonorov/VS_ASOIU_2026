const boardEl = document.getElementById("board");
const statusEl = document.getElementById("status");
const masksEl = document.getElementById("masks");
const pcEl = document.getElementById("pc");

let busy = false;
let syncing = false;
let lastState = null;

function formatMask(value) {
  return `0x${value.toString(16).padStart(3, "0")}`;
}

function statusText(state) {
  if (state.result === "X") return "Победа X";
  if (state.result === "O") return "Победа O";
  if (state.result === "draw") return "Ничья";
  if (state.turn) return `Ход ${state.turn}`;
  return "Игра";
}

function statusClass(state) {
  if (state.result === "X") return "win-x";
  if (state.result === "O") return "win-o";
  if (state.result === "draw") return "draw";
  return "";
}

function updateControls() {
  const over = Boolean(lastState && lastState.game_over);

  document.querySelectorAll("[data-move]").forEach((button) => {
    const isSet = button.dataset.move === "set";
    button.disabled = busy || (over && !isSet);
  });

  document.getElementById("reset").disabled = busy;
  document.getElementById("restart").disabled = busy;
}

function render(state) {
  lastState = state;

  boardEl.replaceChildren();
  state.board.forEach((cell, index) => {
    const element = document.createElement("div");
    element.className = "cell";
    element.dataset.index = String(index);
    element.setAttribute("aria-label", `Клетка ${index + 1}`);

    if (cell.x) {
      element.classList.add("x");
      element.textContent = "X";
    } else if (cell.o) {
      element.classList.add("o");
      element.textContent = "O";
    }

    if (cell.cursor) {
      element.classList.add("cursor");
    }

    boardEl.appendChild(element);
  });

  statusEl.className = `status ${statusClass(state)}`.trim();
  statusEl.textContent = statusText(state);

  masksEl.textContent =
    `X: ${formatMask(state.x_mask)} · O: ${formatMask(state.o_mask)} · ` +
    `cursor: ${formatMask(state.cursor_mask)} · status: 0b${state.status
      .toString(2)
      .padStart(4, "0")}`;
  pcEl.textContent = `PC: ${state.pc}`;

  updateControls();
}

function showError(error) {
  statusEl.className = "status error";
  statusEl.textContent = `Ошибка: ${error.message}`;
}

async function request(path, options = {}) {
  const response = await fetch(path, {
    cache: "no-store",
    ...options,
    headers: {
      "Content-Type": "application/json",
      ...(options.headers || {}),
    },
  });

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    throw new Error(data.error || `HTTP ${response.status}`);
  }
  return data;
}

async function perform(path, body) {
  if (busy) return;

  busy = true;
  updateControls();

  try {
    const state = await request(path, {
      method: "POST",
      body: JSON.stringify(body || {}),
    });
    render(state);
  } catch (error) {
    showError(error);
  } finally {
    busy = false;
    updateControls();
  }
}

function performMove(move) {
  perform("/api/move", { move });
}

function performReset() {
  perform("/api/reset", {});
}

function performRestart() {
  perform("/api/restart", {});
}

async function pollState() {
  if (busy || syncing) return;
  syncing = true;

  try {
    const state = await request("/api/state");
    render(state);
  } catch (error) {
    if (!lastState) {
      showError(error);
    }
  } finally {
    syncing = false;
  }
}

document.querySelectorAll("[data-move]").forEach((button) => {
  button.addEventListener("click", () => performMove(button.dataset.move));
});

document.getElementById("reset").addEventListener("click", performReset);
document.getElementById("restart").addEventListener("click", performRestart);

window.addEventListener("keydown", (event) => {
  if (
    (event.key === "Enter" || event.key === " ") &&
    event.target instanceof HTMLElement &&
    event.target.closest("button")
  ) {
    return;
  }

  const keys = {
    ArrowUp: "up",
    ArrowDown: "down",
    ArrowLeft: "left",
    ArrowRight: "right",
    Enter: "set",
    " ": "set",
    r: "reset",
    R: "reset",
  };

  const action = keys[event.key];
  if (!action) return;

  event.preventDefault();

  if (action === "reset") {
    performReset();
  } else {
    performMove(action);
  }
});

pollState();
setInterval(pollState, 2000);
