#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
k() { kubectl -n "${NAMESPACE:-guess-game}" "$@"; }
k get pods,svc,pvc,hpa
k rollout status deployment/backend --timeout=180s
python3 testar.py "$@"
for tentativa in {1..36}; do
  cpu=$(k get hpa backend -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}')
  replicas=$(k get deployment backend -o jsonpath='{.status.readyReplicas}')
  if [[ $cpu =~ ^[0-9]+$ && ${replicas:-0} -ge 2 ]]; then
    echo "OK | HPA com CPU média de $cpu% | $replicas réplicas prontas"
    exit 0
  fi
  sleep 5
done
k describe hpa backend
echo "Confira o metrics-server e os pods do backend." >&2
exit 1
