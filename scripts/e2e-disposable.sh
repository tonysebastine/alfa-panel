#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(mktemp -d)"
ARTIFACT_DIR="${RUNNER_TEMP:-/tmp}/alfa-e2e-diagnostics"
SOCK="/run/alfa-panel/agent.sock"
SITES="$ROOT/sites"
VHOSTS="$ROOT/vhosts"
SSL="$ROOT/ssl"
CONTAINER="site_python_e2e_example_test"
NETWORK_NAME=""
RUNTIME_DIR_CREATED=false
mkdir -p "$SITES" "$VHOSTS" "$SSL" "$ARTIFACT_DIR"
: >"$ARTIFACT_DIR/agent.log"

diagnostics() {
  local rc=$?
  if (( rc != 0 )); then
    echo "ALFA-PANEL E2E failed (exit=$rc); collecting diagnostics"
    if [[ -f "$ROOT/agent.log" ]]; then cp "$ROOT/agent.log" "$ARTIFACT_DIR/agent.log"; fi
    docker ps -a --no-trunc >"$ARTIFACT_DIR/docker-ps.txt" 2>&1 || true
    docker inspect "$CONTAINER" >"$ARTIFACT_DIR/container-inspect.json" 2>&1 || true
    docker logs --timestamps "$CONTAINER" >"$ARTIFACT_DIR/container.log" 2>&1 || true
    docker network ls >"$ARTIFACT_DIR/docker-networks.txt" 2>&1 || true
    if [[ -S "$SOCK" ]]; then
      curl --max-time 5 --silent --show-error --unix-socket "$SOCK" \
        -H 'Content-Type: application/json' \
        -d '{"operation":"status","domain":"e2e.example.test"}' \
        http://agent/v1/operate >"$ARTIFACT_DIR/final-agent-status.json" 2>&1 || true
    fi
    echo "--- agent log ---"
    cat "$ARTIFACT_DIR/agent.log" 2>/dev/null || true
    echo "--- docker inspect ---"
    cat "$ARTIFACT_DIR/container-inspect.json" 2>/dev/null || true
    echo "--- docker logs ---"
    cat "$ARTIFACT_DIR/container.log" 2>/dev/null || true
    echo "Diagnostic files: $ARTIFACT_DIR"
  fi
  if [[ -n "${AGENT_PID:-}" ]]; then sudo kill "$AGENT_PID" 2>/dev/null || true; wait "$AGENT_PID" 2>/dev/null || true; fi
  docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
  if [[ -n "$NETWORK_NAME" ]]; then docker network rm "$NETWORK_NAME" >/dev/null 2>&1 || true; fi
  if [[ "$RUNTIME_DIR_CREATED" == "true" ]]; then sudo rm -f "$SOCK" 2>/dev/null || true; sudo rmdir /run/alfa-panel 2>/dev/null || true; fi
  sudo rm -rf "$ROOT"
  exit "$rc"
}
trap diagnostics EXIT

agent_request() {
  local label="$1" body="$2" response
  echo "E2E operation: $label"
  response="$(curl --fail --silent --show-error --max-time 90 --unix-socket "$SOCK" \
    -H 'Content-Type: application/json' -d "$body" http://agent/v1/operate)" || {
      echo "Agent operation failed: $label"
      return 1
    }
  printf '%s\n' "$response" | tee "$ARTIFACT_DIR/$label.json"
  if ! grep -q '"ok":true' <<<"$response"; then
    echo "Agent returned a non-success response for $label"
    return 1
  fi
}

command -v docker >/dev/null
command -v curl >/dev/null

cat >"$ROOT/Dockerfile" <<'EOF'
FROM python:3.12-slim-bookworm
RUN pip install --no-cache-dir fastapi==0.116.1 uvicorn==0.35.0
EOF
docker build -t alfa-e2e-python:local "$ROOT"

(cd go-src && go build -o "$ROOT/panel-agentd" ./cmd/panel-agentd)
if [[ -e /run/alfa-panel || -L /run/alfa-panel ]]; then
  echo "Refusing to reuse pre-existing /run/alfa-panel runtime directory"
  exit 1
fi
sudo install -d -o root -g "$(id -g)" -m 2750 /run/alfa-panel
RUNTIME_DIR_CREATED=true
sudo env PANEL_AGENT_ALLOWED_UID="$(id -u)" PANEL_SITES_DIR="$SITES" PANEL_PROXY_VHOST_DIR="$VHOSTS" PANEL_PROXY_SSL_DIR="$SSL" PANEL_AGENT_SOCKET="$SOCK" PANEL_SKIP_PROXY_ACTIVATION=true "$ROOT/panel-agentd" >"$ROOT/agent.log" 2>&1 &
AGENT_PID=$!
for _ in {1..50}; do
  [[ -S "$SOCK" ]] && break
  if ! kill -0 "$AGENT_PID" 2>/dev/null; then
    echo "Agent process exited before creating its socket"
    break
  fi
  sleep .1
done
if [[ ! -S "$SOCK" ]]; then
  echo "Agent socket was not created"
  cat "$ROOT/agent.log" || true
  exit 1
fi

NETWORK_SUFFIX="$(printf '%s' 'e2e.example.test' | sha256sum | cut -c1-12)"
NETWORK_NAME="panel-site-e2e_example_test-$NETWORK_SUFFIX"
export NETWORK_NAME
payload='{"domain":"e2e.example.test","type":"python","base_dir":"'"$SITES"'","network_name":"'"$NETWORK_NAME"'","port":8000,"resources":{"cpu_limit":"1","memory_limit":"512M","memory_reservation":"128M","pids_limit":100},"security":{"no_new_privileges":true,"drop_caps":["ALL"],"add_caps":[],"read_only_rootfs":true,"uid":1001,"gid":1001},"python":{"python_version":"3.12","image":"alfa-e2e-python:local","runner":"uvicorn","app_module":"main:app","workers":1,"threads":1,"auto_install_reqs":false,"virtualenv_path":"/opt/venv"},"proxy":{"enable_ssl":false,"enable_websocket":true,"max_body_size_mb":100,"upstream_port":8000,"hsts":false},"env_vars":{}}'
agent_request create-site '{"operation":"create_site","domain":"e2e.example.test","payload":'"$payload"'}'

mkdir -p "$SITES/e2e.example.test/app"
sudo tee "$SITES/e2e.example.test/app/main.py" >/dev/null <<'EOF'
from fastapi import FastAPI
app = FastAPI()
@app.get("/healthz")
def healthz(): return {"status":"ok"}
EOF

agent_request start '{"operation":"start","domain":"e2e.example.test"}'
state=""
for _ in {1..60}; do
  state="$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || true)"
  [[ "$state" == "true" ]] && break
  sleep .5
done
if [[ "$state" != "true" ]]; then
  echo "Container did not reach running state (last state: ${state:-not found})"
  docker ps -a --no-trunc || true
  docker logs "$CONTAINER" 2>&1 || true
  exit 1
fi

agent_request status '{"operation":"status","domain":"e2e.example.test"}'
agent_request backup-create '{"operation":"backup_create","domain":"e2e.example.test"}'
agent_request stop '{"operation":"stop","domain":"e2e.example.test"}'
agent_request delete '{"operation":"delete","domain":"e2e.example.test","purge":true}'

echo "ALFA-PANEL disposable Docker E2E: PASS"
