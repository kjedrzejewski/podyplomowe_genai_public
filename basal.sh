#!/usr/bin/env bash
# Serwer basal-omni-2.0-mini (plik edge F16) działający w tle na hoście, na GPU Maca z Apple Silicon (Metal).
#
#   ./basal.sh start      uruchamia serwer w tle; za pierwszym razem instaluje go i pobiera model (ok. 15 GB)
#   ./basal.sh stop       zatrzymuje serwer
#   ./basal.sh restart    zatrzymuje serwer i uruchamia go ponownie
#   ./basal.sh status     pokazuje, czy serwer działa
#   ./basal.sh log        pokazuje log na bieżąco (wyjście: Ctrl+C, serwer działa dalej)
#   ./basal.sh test       wysyła przykładowe zapytanie do działającego serwera
#
# Adres serwera:
#   na hoście             http://127.0.0.1:22725
#   z code-server         http://host.docker.internal:22725
#
# Wszystko, co należy do serwera, jest w folderze basal/ obok skryptu. Kontenery go nie widzą, git i Dropbox go pomijają.
#   basal/logs/basal.log        komunikaty serwera: start, ostrzeżenia, błędy
#   basal/logs/decyzje.jsonl    jedna linia JSON na zapytanie: czas i odpowiedzi z prawdopodobieństwami, bez treści zapytania
#   basal/models, basal/venv    model i środowisko Pythona (po usunięciu folderu start zainstaluje wszystko od nowa)
#
# Ustawienia, które można zmienić przed komendą start lub restart, np. PORT=22726 ./basal.sh start
#   PORT        port serwera (domyślnie 22725, czyli BASAL na klawiaturze telefonu)
#   BASAL_HOME  inny folder na środowisko, model i logi (domyślnie basal/ obok skryptu; podawaj go przy każdej komendzie)
#   GGUF_FILE   inny plik edge tego modelu, np. basal-omni-2.0-mini-edge-Q8.gguf

set -euo pipefail

BASAL_VERSION="3.0.7"
MODEL_REPO="Remek/basal-omni-2.0-mini"        # stąd tokenizer, format promptu i konfiguracja (bez wag)
GGUF_REPO="Remek/basal-omni-2.0-mini-GGUF"    # stąd plik z wagami
GGUF_FILE="${GGUF_FILE:-basal-omni-2.0-mini-edge-F16.gguf}"

PORT="${PORT:-22725}"
BASAL_HOME="${BASAL_HOME:-$(cd "$(dirname "$0")" && pwd -P)/basal}"
VENV="$BASAL_HOME/venv"
MODELS="$BASAL_HOME/models"
LOGS="$BASAL_HOME/logs"
SERVER_LOG="$LOGS/basal.log"
DECISION_LOG="$LOGS/decyzje.jsonl"
PID_FILE="$BASAL_HOME/basal.pid"              # numer procesu i port serwera działającego w tle
MIN_FREE_GB=20

# Bez tych ustawień konfiguracja modelu i Python trafiłyby do katalogu domowego
export HF_HUB_CACHE="$BASAL_HOME/huggingface"
export UV_PYTHON_INSTALL_DIR="$BASAL_HOME/python"

info() { printf '==> %s\n' "$*"; }
fail() { printf 'Błąd: %s\n' "$*" >&2; exit 1; }

# Sprawdza, czy działa serwer uruchomiony tym skryptem, i ustawia SERVER_PID oraz SERVER_PORT.
# Porównuje też polecenie procesu: po restarcie komputera numer z pliku może należeć do innego programu.
find_server() {
  [ -f "$PID_FILE" ] || return 1
  read -r SERVER_PID SERVER_PORT < "$PID_FILE" || return 1
  case "$(ps -ww -p "$SERVER_PID" -o args= 2>/dev/null)" in
    *"$VENV/bin/basal-serve"*) return 0 ;;
    *) return 1 ;;
  esac
}

# Serwer odpowiada na /health kodem 503, gdy ładuje model, a 200, gdy jest gotowy
is_ready() { curl -sf --max-time 2 "http://127.0.0.1:$1/health" >/dev/null 2>&1; }

installed() {
  "$VENV/bin/python" - "$BASAL_VERSION" >/dev/null 2>&1 <<'PY'
import sys
from importlib.metadata import version
version("basal-edge")
sys.exit(version("basal-engine") != sys.argv[1])
PY
}

# Sprawdza komputer, a za pierwszym razem instaluje środowisko i pobiera model
prepare() {
  # 1. Komputer i port
  [ "$(uname -s)" = "Darwin" ] || fail "ten skrypt działa tylko na macOS."
  [ "$(uname -m)" = "arm64" ] || fail "terminal działa pod Rosettą albo to Mac z Intelem. Potrzebny natywny terminal arm64."
  if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    fail "port $PORT jest zajęty przez inny program. Wybierz inny, np. PORT=22726 ./basal.sh start"
  fi
  mkdir -p "$MODELS" "$LOGS"
  xattr -w com.dropbox.ignored 1 "$BASAL_HOME"    # bez tego Dropbox wysyłałby do chmury model, środowisko i logi

  # 2. Środowisko Pythona (natywny arm64, osobne dla basala)
  if ! installed; then
    command -v uv >/dev/null 2>&1 || fail "brakuje programu uv. Zainstaluj go: brew install uv"
    if [ ! -x "$VENV/bin/python" ]; then
      info "Tworzę środowisko Pythona w $VENV"
      uv venv --python cpython-3.12-macos-aarch64-none "$VENV"
    fi
    info "Instaluję basal-engine $BASAL_VERSION z trybem edge"
    uv pip install --python "$VENV/bin/python" "basal-engine[edge]==$BASAL_VERSION"
  fi

  # 3. Wagi modelu (przerwane pobieranie można wznowić, uruchamiając skrypt ponownie)
  if [ ! -f "$MODELS/$GGUF_FILE" ]; then
    local free_gb
    free_gb="$(df -Pk "$MODELS" | awk 'NR == 2 { print int($4 / 1024 / 1024) }')"
    [ "$free_gb" -ge "$MIN_FREE_GB" ] || fail "za mało miejsca: wolne $free_gb GB, potrzeba co najmniej $MIN_FREE_GB GB."
    info "Pobieram $GGUF_FILE"
    "$VENV/bin/hf" download "$GGUF_REPO" "$GGUF_FILE" --local-dir "$MODELS"
  fi
}

start_server() {
  if find_server; then
    info "Serwer już działa (PID $SERVER_PID): http://127.0.0.1:$SERVER_PORT"
    return
  fi
  prepare

  printf '\n=== %s  start: port %s, %s ===\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$PORT" "$GGUF_FILE" >> "$SERVER_LOG"
  local log_start pid
  log_start="$(wc -c < "$SERVER_LOG")"

  # --edge-device metal   zamiast 'auto': bez GPU ma zgłosić błąd, a nie po cichu liczyć na CPU
  # --allowed-hosts       zapytania z code-server przychodzą pod tą nazwą, bez tej opcji serwer odrzuca je kodem 403
  # set -m                osobna grupa procesów: Ctrl+C w tym terminalu nie zatrzyma serwera
  # HF_HUB_...            bez pasków postępu, które zaśmiecałyby log
  set -m
  HF_HUB_DISABLE_PROGRESS_BARS=1 nohup "$VENV/bin/basal-serve" \
    --mode edge \
    --model "$MODEL_REPO" \
    --gguf "$MODELS/$GGUF_FILE" \
    --edge-device metal \
    --host 127.0.0.1 \
    --port "$PORT" \
    --allowed-hosts host.docker.internal \
    --log-decisions "$DECISION_LOG" \
    < /dev/null >> "$SERVER_LOG" 2>&1 &
  pid=$!
  set +m
  echo "$pid $PORT" > "$PID_FILE"

  info "Uruchamiam serwer w tle (PID $pid) i czekam, aż załaduje model"
  for _ in $(seq 600); do
    if is_ready "$PORT"; then
      info "Serwer działa: http://127.0.0.1:$PORT, z code-server http://host.docker.internal:$PORT"
      info "Logi: $LOGS"
      return
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      rm -f "$PID_FILE"
      tail -c "+$((log_start + 1))" "$SERVER_LOG" | tail -n 20 >&2
      fail "serwer zakończył się przy starcie. Powyżej koniec logu $SERVER_LOG"
    fi
    sleep 1
  done
  fail "serwer działa, ale przez 10 minut nie zgłosił gotowości. Sprawdź log: ./basal.sh log"
}

stop_server() {
  if ! find_server; then
    rm -f "$PID_FILE"
    info "Serwer nie działa"
    return
  fi
  info "Zatrzymuję serwer (PID $SERVER_PID)"
  kill "$SERVER_PID"
  # Serwer ma do 25 s na dokończenie rozpoczętych zapytań, dlatego siłą kończymy go dopiero po 30 s
  for _ in $(seq 60); do
    find_server || break
    sleep 0.5
  done
  if find_server; then
    info "Serwer nie zareagował, kończę go siłą"
    kill -9 "$SERVER_PID"
    sleep 1
  fi
  rm -f "$PID_FILE"
  info "Serwer zatrzymany"
}

show_status() {
  if ! find_server; then
    info "Serwer nie działa"
    return 1
  fi
  if is_ready "$SERVER_PORT"; then
    info "Serwer działa (PID $SERVER_PID): http://127.0.0.1:$SERVER_PORT, z code-server http://host.docker.internal:$SERVER_PORT"
  else
    info "Serwer jest uruchomiony (PID $SERVER_PID), ale nie jest gotowy: ładuje model albo się zawiesił"
  fi
  info "Logi: $LOGS"
}

show_log() {
  [ -f "$SERVER_LOG" ] || fail "nie ma jeszcze logu $SERVER_LOG. Uruchom serwer: ./basal.sh start"
  tail -n 50 -f "$SERVER_LOG"
}

send_test() {
  find_server || fail "serwer nie działa. Uruchom go: ./basal.sh start"
  curl -sS --fail-with-body "http://127.0.0.1:$SERVER_PORT/v1/systemone" \
    -H 'content-type: application/json' \
    -d '{
      "state": "Klient: od wczoraj nie mogę zalogować się do bankowości internetowej, system pokazuje błąd hasła.",
      "questions": {
        "dzial": {
          "type": "choice",
          "instructions": "Do którego działu skierować zgłoszenie?",
          "criteria": {
            "karty": "Reklamacje kart",
            "online": "Wsparcie bankowości elektronicznej",
            "kredyty": "Kredyty"
          }
        },
        "pilne": {
          "type": "noul",
          "instructions": "Czy klient nie może korzystać z usługi?"
        }
      }
    }' || fail "serwer na porcie $SERVER_PORT nie odpowiedział poprawnie. Sprawdź: ./basal.sh status"
  echo
}

case "${1:-}" in
  start) start_server ;;
  stop) stop_server ;;
  restart) stop_server; start_server ;;
  status) show_status ;;
  log) show_log ;;
  test) send_test ;;
  *) fail "podaj polecenie: ./basal.sh start | stop | restart | status | log | test" ;;
esac
