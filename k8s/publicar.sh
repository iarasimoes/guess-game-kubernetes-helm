#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
usuario=${1:?Informe o usuário do Docker Hub}
tag=${2:-1.0.0}
[[ $usuario =~ ^[a-z0-9][a-z0-9_-]*$ && $tag =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || exit 2
values=k8s/guess-game/values.yaml
for app in backend frontend; do
  contexto=.
  if [[ $app == frontend ]]; then contexto=./frontend; fi
  imagem="docker.io/$usuario/puc-guess-game-$app:$tag"
  docker build --platform linux/amd64 -t "$imagem" "$contexto"
  docker push "$imagem"
done
pg="docker.io/$usuario/puc-guess-game-postgres:16-alpine"
docker pull --platform linux/amd64 docker.io/library/postgres:16-alpine
docker tag docker.io/library/postgres:16-alpine "$pg"
docker push "$pg"
sed -i -E "s|^dockerHub:.*|dockerHub: \"$usuario\"|;1,/^postgres:/s|^  tag:.*|  tag: \"$tag\"|" "$values"
echo "Imagens enviadas. Confira a visibilidade pública e inclua $values no commit."
