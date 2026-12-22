#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"
[[ $(kubectl config current-context) == k3d-lab ]] || { echo 'Selecione k3d-lab com kubectl config use-context k3d-lab'; exit 1; }
helm lint ./k8s/guess-game --strict
ns="guess-teste-$(date +%s)-$$"
k() { kubectl --context k3d-lab -n "$ns" "$@"; }
log=$(mktemp)
pid=""
limpar() {
  if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || true; fi
  rm -f "$log"
  kubectl --context k3d-lab delete namespace "$ns" --wait=false
}
kubectl --context k3d-lab create namespace "$ns"
trap limpar EXIT
if ! helm upgrade --install jogo ./k8s/guess-game --kube-context k3d-lab -n "$ns" --wait --timeout 10m; then
  k get pods,pvc
  k get events --sort-by=.metadata.creationTimestamp | tail -20
  exit 1
fi
[[ $(k get pvc data-postgres-0 -o jsonpath='{.status.phase}') == Bound ]]
k port-forward --address 127.0.0.1 svc/frontend :80 >"$log" 2>&1 &
pid=$!
for n in {1..60}; do
  porta=$(sed -nE 's/^Forwarding from 127\.0\.0\.1:([0-9]+) .*/\1/p' "$log" | head -1)
  if [[ -n $porta ]] && curl -fsS --max-time 3 "http://127.0.0.1:$porta/api/health" >/dev/null 2>&1; then
    NAMESPACE="$ns" URL="http://127.0.0.1:$porta" bash k8s/verificar.sh
    echo "OK | Instalação isolada, PVC, frontend, Flask e métricas do HPA"
    exit 0
  fi
  kill -0 "$pid" 2>/dev/null || break
  sleep 2
done
tail "$log"
exit 1
