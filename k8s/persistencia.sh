#!/usr/bin/env bash
# Teste opcional. Recria somente o pod do banco e renova as conexões do Flask.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(kubectl config current-context) == k3d-lab ]] || { echo "Use o contexto k3d-lab."; exit 1; }
k() { kubectl --context k3d-lab -n guess-game "$@"; }
[[ $(k get sts postgres -o jsonpath='{.metadata.annotations.meta\.helm\.sh/release-name}') == jogo ]] || exit 1
[[ $(k get pvc data-postgres-0 -o jsonpath='{.status.phase}') == Bound ]] || exit 1
mkdir -p docs/evidencias
arquivo="docs/evidencias/persistencia-$(date -u +%Y%m%dT%H%M%SZ).txt"
uid() { k get "$1" -o jsonpath='{.metadata.uid}'; }
{
  date -u
  pod=$(uid pod/postgres-0)
  pvc=$(uid pvc/data-postgres-0)
  [[ -n $pod && -n $pvc ]]
  echo "Antes | Pod $pod | PVC $pvc"
  resultado=$(python3 k8s/testar.py)
  echo "$resultado"
  id=${resultado##* }
  [[ $id =~ ^[a-zA-Z0-9]{8}$ ]]
  k delete pod postgres-0 --wait=true --timeout=120s
  for n in {1..90}; do
    novo=$(uid pod/postgres-0 2>/dev/null || true)
    if [[ -n $novo && $novo != "$pod" ]]; then break; fi
    sleep 2
  done
  [[ -n $novo && $novo != "$pod" ]] || { echo "Pod novo não encontrado"; exit 1; }
  k wait --for=condition=Ready pod/postgres-0 --timeout=180s
  k rollout restart deployment/backend
  k rollout status deployment/backend --timeout=180s
  atual=$(uid pvc/data-postgres-0)
  echo "Depois | Pod $novo | PVC $atual"
  [[ $pvc == "$atual" ]] || { echo "O PVC mudou"; exit 1; }
  python3 k8s/testar.py "$id"
  echo "OK | Mesmo PVC e mesma partida após a recriação do PostgreSQL."
} 2>&1 | tee "$arquivo"
