# Guess Game • Unidade II — Kubernetes

Reimplementação do [Guess Game](https://github.com/fams/guess_game) em **k3d**, com Helm, HPA e armazenamento persistente. Acesso pelo frontend em **http://127.0.0.1:18084**. Os comandos abaixo usam imagens públicas do Docker Hub e dispensam build e arquivo .env.

**Resultados na OVA** • O HPA passou de 2 para 5 réplicas e voltou a 2. O ReplicaSet repôs um pod do Flask. Após a troca do pod PostgreSQL e a reconexão do backend, o jogo recuperou a mesma partida no mesmo PVC. [Ver os testes e as capturas](docs/kubernetes/README.md).

## 1. Executar na OVA do curso

Use Bash no Linux amd64 com Docker ativo, acesso ao Docker Hub, Git, curl e Python 3. A [OVA do curso](https://storage.googleapis.com/iec-containers-orquestration/iec-containers.zip) inclui os instaladores em `~/curso/cursodocker/vm/`. O laboratório foi executado com Docker 29.4.0, k3d 5.8.3, K3s 1.31.5, kubectl 1.31.14 e Helm 3.19.4.

### Obter o projeto

Em um diretório novo, execute os comandos abaixo. Se já clonou o repositório, abra a pasta que contém este README.

```bash
git clone https://github.com/iarasimoes/guess-game-kubernetes-helm.git
cd guess-game-kubernetes-helm
```

### Preparar as ferramentas

Se já tiver as ferramentas acima, siga para **Instalar o jogo**. Em uma OVA recém-importada, siga o manual `~/curso/cursodocker/vm/DOCKER-INSTALL-UBUNTU.MD` ou use os pacotes do cache da OVA como no laboratório. O exemplo pressupõe o usuário de laboratório com sudo e acesso à rede. O grupo docker dá acesso administrativo à VM.

```bash
sudo apt update
sudo apt install -y ca-certificates curl git python3
sudo apt install -y ~/curso/cache/{containerd.io,docker-ce,docker-ce-cli,docker-buildx-plugin,docker-compose-plugin}_*.deb
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
```

Após entrar novamente na sessão, volte à raiz do projeto. Execute o instalador de k3d do professor se ainda não estiver instalado.

```bash
bash ~/curso/cursodocker/vm/scripts/install-k3d-from-cache.sh
```

**kubectl** — Se o kubectl estiver ausente ou a cópia do cache apresentar falha de segmentação, instale a cópia oficial verificada para Linux amd64 em uma pasta do usuário.

```bash
(
  set -e
  mkdir -p "$HOME/.local/bin"
  cd "$(mktemp -d)"
  base=https://dl.k8s.io/release/v1.31.14/bin/linux/amd64
  curl -fsSLO "$base/kubectl"
  curl -fsSLO "$base/kubectl.sha256"
  echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check
  install -m 0755 kubectl "$HOME/.local/bin/kubectl"
)
export PATH="$HOME/.local/bin:$PATH"
kubectl version --client
```

**Helm 3.19.4** — Se necessário, instale o binário oficial Linux amd64 na conta do usuário. A verificação SHA-256 precede a instalação.

```bash
(
  set -e
  mkdir -p "$HOME/.local/bin"
  temp=$(mktemp -d)
  cd "$temp"
  arquivo=helm-v3.19.4-linux-amd64.tar.gz
  curl -fsSL --retry 3 "https://get.helm.sh/$arquivo" -o "$arquivo"
  echo "759c656fbd9c11e6a47784ecbeac6ad1eb16a9e76d202e51163ab78504848862  $arquivo" | sha256sum -c -
  tar -xzf "$arquivo" linux-amd64/helm
  install -m 0755 linux-amd64/helm "$HOME/.local/bin/helm"
)
export PATH="$HOME/.local/bin:$PATH"
helm version --short
```

### Instalar o jogo

Na raiz do projeto, confira o ambiente. Em outra sessão SSH, repita a exportação do PATH caso tenha instalado os binários na conta local.

```bash
export PATH="$HOME/.local/bin:$PATH"
docker info >/dev/null
k3d version
kubectl version --client
helm version --short
k3d cluster list
```

Se lab já estiver em execução, pule a criação. Se estiver parado, use `k3d cluster start lab`. Para um laboratório novo, use o arquivo do professor na OVA (um servidor e dois agentes). A cópia em k8s permite reproduzir a configuração em outra máquina com k3d.

```bash
k3d cluster create --config ./k8s/curso.yaml --wait
```

Na raiz do repositório, instale a aplicação no contexto do curso.

```bash
kubectl config use-context k3d-lab
kubectl get nodes
kubectl get storageclass local-path
kubectl -n kube-system rollout status deployment/metrics-server --timeout=180s
helm upgrade --install jogo ./k8s/guess-game -n guess-game --create-namespace --wait --timeout 10m
kubectl -n guess-game get pods,svc,pvc,hpa
kubectl -n guess-game port-forward svc/frontend 18084:80
```

Deixe o terminal aberto e acesse [o jogo](http://127.0.0.1:18084) no navegador da OVA. Para acessar do computador hospedeiro via SSH, use `ssh -N -L 18084:127.0.0.1:18084 usuario@IP_DA_OVA` com os dados da VM. Se a porta estiver ocupada, pare o Compose anterior ou escolha outra porta local e ajuste a variável URL dos testes.

Se o VirtualBox mapear 127.0.0.1:2222 para a porta SSH 22 da VM, abra o túnel no PowerShell do Windows com `ssh -N -L 18084:127.0.0.1:18084 -p 2222 aluno01@127.0.0.1`. Mantenha o túnel e o port-forward abertos.

## 2. Verificar a entrega

Em outro terminal, na mesma pasta, execute após a instalação.

```bash
bash k8s/verificar.sh
```

O teste acessa o HTML, consulta /api/health, cria uma partida com a palavra **nuvem** e testa um erro e um acerto pelo NGINX. Anote o ID exibido. O script espera até três minutos pela leitura de CPU do HPA e por pelo menos dois pods prontos. O PVC data-postgres-0 deve aparecer como Bound. Para outra porta, use por exemplo `URL=http://127.0.0.1:8080 bash k8s/verificar.sh`.

### Demonstrar o HPA

Em um terminal, acompanhe o número de réplicas e o percentual de CPU.

```bash
kubectl -n guess-game get hpa backend -w
```

Em outro, gere requisições pelo frontend por dois minutos. O pod temporário usa o shell da imagem Alpine do frontend. A carga consulta apenas a rota de saúde.

```bash
bash k8s/carga.sh
kubectl -n guess-game top pods
kubectl -n guess-game describe hpa backend
```

Cada backend solicita 100m de CPU. O alvo de 60% equivale a 60m médios por pod. Sob carga sustentada, espere crescimento de 2 até no máximo 5 réplicas. O resultado depende da CPU disponível e das amostras coletadas. A redução tem janela de estabilização de 120 segundos e pode demorar mais. Confira os eventos do HPA. Use Ctrl+C para encerrar a observação.

### Demonstrar persistência (opcional, com breve indisponibilidade)

No contexto k3d-lab, mantenha o port-forward aberto e execute em outra sessão da VM.

```bash
bash k8s/persistencia.sh
```

O teste cria uma partida com a palavra de laboratório nuvem, exclui apenas o pod postgres-0 e aguarda um novo pod pronto. O Flask original mantém uma conexão por processo e /health não consulta o banco. O script reinicia o Deployment backend para renovar as conexões e verifica a mesma partida e a identidade do PVC. O registro fica em docs/evidencias. A prova cobre a troca do pod no cluster. Excluir o nó ou o cluster pode apagar os dados locais.

### Repetir a instalação sem alterar a primeira

Em um clone novo com o contexto k3d-lab ativo, execute `bash k8s/validar-limpo.sh`. O script instala o mesmo chart em um namespace novo, usa uma porta local livre e verifica o jogo, o PVC e as métricas. Ao terminar, remove apenas o namespace temporário que criou. O cluster é compartilhado e pode reutilizar imagens em cache.

## 3. Componentes e decisões

| Componente | Função |
|---|---|
| Deployment frontend e Service frontend, porta 80 | NGINX entrega a compilação React feita com Node 18.17.0. O port-forward acessa somente o frontend. |
| ConfigMap nginx-config | Substitui a lista fixa do Compose. O proxy remove /api/ e envia as requisições ao Service backend. A aplicação React usa caminhos relativos. |
| Deployment backend e Service backend, porta 5000 | Flask em Python 3.12. O Service distribui as conexões entre pods prontos, inclusive os criados pelo HPA. O init container espera o banco aceitar conexões. |
| HPA autoscaling/v2 | Controla as réplicas do backend usando métricas de CPU do metrics-server do k3d. O Deployment não fixa replicas para evitar desfazer o escalonamento no upgrade. |
| StatefulSet postgres e dois Services | Uma instância PostgreSQL 16. O Service headless fornece identidade de rede e o ClusterIP postgres atende o Flask na porta 5432. |
| PVC e ConfigMap postgres-init | O provisionador local-path fornece 1 GiB. O SQL cria a tabela game antes da primeira conexão dos backends em um volume novo. |
| Secret guess-db | O Helm gera a senha no primeiro install e reutiliza o Secret nos upgrades conectados ao cluster. A aplicação original imprime configurações no início. Não publique logs brutos nem use credenciais reais neste laboratório. |

O Kubernetes reinicia containers encerrados e os controladores repõem pods removidos. As sondas de prontidão evitam tráfego para pods indisponíveis. Frontend e backend também têm sondas de vida. Os Services são internos ao cluster. Não há dependência de Ingress.

## 4. Atualização e diagnóstico

O chart fica em [k8s/guess-game](k8s/guess-game). Edite a tag correspondente em [values.yaml](k8s/guess-game/values.yaml) para uma versão já publicada e execute os comandos abaixo. Para PostgreSQL, mantenha a versão principal 16 até planejar uma migração com backup. Se o banco reiniciar, renove as conexões como no teste de persistência.

```bash
helm lint ./k8s/guess-game --strict
helm upgrade --install jogo ./k8s/guess-game -n guess-game --create-namespace --wait --timeout 10m
helm history jogo -n guess-game
```

Se o frontend for recriado, inicie o port-forward novamente. Para investigar falhas, use os comandos abaixo.

```bash
kubectl -n guess-game get events --sort-by=.metadata.creationTimestamp
kubectl -n guess-game get endpoints backend postgres
kubectl -n guess-game describe pvc data-postgres-0
kubectl -n guess-game describe hpa backend
kubectl top nodes
```

- **ImagePullBackOff** — confira nomes, tags, visibilidade pública, rede e limite de pulls do Docker Hub.
- **HPA com unknown** — aguarde as primeiras amostras. Se persistir, verifique o metrics-server em kube-system e a saída de kubectl top nodes.
- **PVC Pending** — verifique a classe local-path, o provisionador e a disponibilidade do nó.
- **Erro 500 após queda do banco** — aguarde o PostgreSQL ficar pronto e reinicie o Deployment backend.

Para interromper apenas o acesso, use Ctrl+C no port-forward. Para remover definitivamente o laboratório, exclua o namespace dedicado com `kubectl delete namespace guess-game`. **Isso apaga também os dados e a senha.** Evite desinstalar apenas a release e reinstalar sobre o PVC antigo, pois o novo Secret teria outra senha.

## 5. Publicação pela autora

Esta etapa é exclusiva da manutenção das imagens. O avaliador começa na seção 1.

| Repositório no Docker Hub | Tag |
|---|---|
| [iarasimoes/puc-guess-game-frontend](https://hub.docker.com/r/iarasimoes/puc-guess-game-frontend) | 1.0.0 |
| [iarasimoes/puc-guess-game-backend](https://hub.docker.com/r/iarasimoes/puc-guess-game-backend) | 1.0.0 |
| [iarasimoes/puc-guess-game-postgres](https://hub.docker.com/r/iarasimoes/puc-guess-game-postgres) | 16-alpine |

Crie os três repositórios públicos na conta da autora. Em Linux amd64 com Docker, execute na raiz do projeto.

```bash
docker login -u iarasimoes
bash k8s/publicar.sh iarasimoes 1.0.0
```

O script compila as duas imagens da aplicação e republica a imagem oficial postgres:16-alpine sem alterar seu conteúdo. A instalação do binário de testes Cypress é dispensada no build do React. Para uma nova versão da aplicação, use uma tag inédita e versione o values.yaml atualizado. Confira a instalação em um cluster limpo, sem credenciais de registro, antes de enviar a URL do GitHub.

Os fontes do jogo foram preservados. A versão Compose permanece documentada em [README-compose.md](README-compose.md). As capturas antigas em docs/screenshots pertencem à Unidade I.
