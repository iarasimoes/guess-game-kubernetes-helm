#!/usr/bin/env bash
set -euo pipefail
# Somente no cluster local de teste. A carga termina automaticamente.
[[ $(kubectl config current-context) == k3d-* ]] || { echo "Selecione o contexto k3d."; exit 1; }
imagem=$(kubectl -n guess-game get deployment frontend -o jsonpath='{.spec.template.spec.containers[0].image}')
kubectl -n guess-game run "carga-$$" --rm -i --restart=Never --image="$imagem" --command -- sh -c '
fim=$(( $(date +%s) + 120 ))
for i in 1 2 3 4 5 6; do
  (while [ "$(date +%s)" -lt "$fim" ]; do
    wget -T 3 -q -O /dev/null http://frontend/api/health || sleep 1
  done) &
done
wait'
