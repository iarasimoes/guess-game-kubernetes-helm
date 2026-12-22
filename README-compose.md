# Guess Game — Docker Compose

Implementação de infraestrutura para o projeto educacional [Guess Game](https://github.com/fams/guess_game), utilizando **Docker Compose, Flask, React, NGINX e PostgreSQL**. A proposta é executar a aplicação original de forma containerizada, com balanceamento entre duas instâncias do backend, persistência de dados e reinício automático dos containers.

**Escopo:** foram adicionados arquivos de infraestrutura e documentação. **A lógica do jogo em Flask e React foi preservada**, conforme a orientação da atividade.

## 1. Arquitetura e decisões de design

```text
Navegador — http://localhost:18084
              |
              v
       NGINX + React
       (serviço frontend)
              | /api/*
              v
     NGINX upstream (round-robin)
          /               \
         v                 v
  Flask backend1      Flask backend2
     Python 3.12        Python 3.12
         \                 /
          v               v
        PostgreSQL 16
      volume Docker pgdata
```

| Serviço | Função | Decisão adotada |
|---|---|---|
| `frontend` | Compilar o React e servir a interface via NGINX | Build multi-stage com Node **18.17.0** e NGINX; o frontend não precisa de um servidor Node em execução |
| `backend1` e `backend2` | Executar o mesmo aplicativo Flask | Duas instâncias da mesma imagem Python **3.12**; portas internas `5000`, sem publicação direta no host |
| `postgres` | Armazenar as partidas | PostgreSQL **16** com volume nomeado `pgdata`, independente dos containers |
| NGINX | Proxy reverso e balanceamento | Encaminha `/api/*` para os dois backends por **round-robin**, que é o algoritmo padrão do NGINX |

**Redes:** `app-net` comunica o NGINX com os dois backends. `db-net` conecta os backends ao PostgreSQL e é uma rede interna do Docker. O banco não tem porta publicada para acesso externo.

**Integração:** o NGINX encaminha `/api/create`, `/api/guess/<game_id>` e `/api/health` para as rotas originais do Flask (`/create`, `/guess/<game_id>` e `/health`). A variável `REACT_APP_BACKEND_URL=/api` é aplicada durante o build do React. A conexão dos backends ao PostgreSQL usa variáveis `FLASK_DB_*` definidas no Compose.

**Resiliência:** os serviços usam `restart: unless-stopped`, de modo que processos encerrados inesperadamente possam ser reiniciados pelo Docker. As verificações de saúde e a dependência do banco ajudam a ordenar a inicialização. A arquitetura mantém o atendimento quando apenas um backend fica indisponível; o NGINX, entretanto, é uma instância única, não um cluster de alta disponibilidade.

## 2. Arquivos de infraestrutura

```text
guess-game/
├── docker-compose.yml       # Serviços, redes, volume e política de reinício
├── Dockerfile               # Imagem do backend Flask (Python 3.12)
├── frontend/
│   ├── Dockerfile           # Build React (Node 18) + execução no NGINX
│   └── nginx.conf           # Proxy reverso e upstream com dois backends
├── postgres/
│   └── init.sql             # Estrutura inicial da tabela game
├── .env.example             # Exemplo das variáveis e versões
├── .gitignore              # Exclui .env, logs, dependências e arquivos gerados
├── docs/
│   ├── README-original.md   # README do projeto original
│   └── screenshots/         # Evidências de uso do aplicativo
└── README.md
```

Os demais arquivos do repositório são os fontes originais do jogo. Nenhuma modificação nas regras de negócio foi necessária.

## 3. Instalação e execução

**Pré-requisitos:** Docker Engine ou Docker Desktop com o plugin Docker Compose e acesso à internet para baixar imagens e dependências. Não é preciso instalar Flask, Node ou PostgreSQL diretamente no sistema hospedeiro.

No terminal, entre na **raiz do projeto**, onde está `docker-compose.yml`:

```bash
cp .env.example .env
```

Edite `.env` e substitua `POSTGRES_PASSWORD` por uma senha própria. Esse arquivo não deve ser versionado no Git. Depois execute:

```bash
docker compose config --quiet
docker compose up -d --build
docker compose ps -a
```

O primeiro comando valida o Compose; o segundo constrói as imagens e inicia os serviços; o terceiro mostra os containers e seus estados. O primeiro build pode levar algum tempo por causa das dependências do React.

### URL de acesso

**Após `docker compose up -d --build`, acesse: http://localhost:18084** no navegador da máquina onde a porta do Docker está disponível.

Por padrão, a publicação é `127.0.0.1:18084:80`, ou seja, **o acesso é local à máquina que executa o Docker**. Essa escolha evita publicar o serviço na rede sem necessidade.

Se os containers estiverem em uma **máquina virtual ou servidor remoto**, é possível usar um túnel SSH a partir do computador do usuário:

```bash
ssh -N -L 18084:127.0.0.1:18084 usuario@servidor
```

Com o túnel aberto, acesse **http://localhost:18084** no navegador do computador local. Substitua `usuario@servidor` pelas informações do ambiente utilizado. O encaminhamento de porta precisa estar permitido no SSH do servidor.

**Uso:** clique em **Create a Game**, informe a palavra secreta e guarde o *Game ID*. Em **Join a Game**, utilize o ID e envie as tentativas até acertar a palavra.

## 4. Verificação dos requisitos

Execute os comandos na raiz do projeto, na máquina com Docker.

**Saúde do serviço e proxy reverso:**

```bash
curl -i http://127.0.0.1:18084/api/health
```

O resultado esperado inclui HTTP `200` e `{"status":"ok"}`, indicando que a rota do backend foi atendida por meio do NGINX.

**Balanceamento de carga:** em um terminal, acompanhe os registros dos dois backends:

```bash
docker compose logs -f backend1 backend2
```

Em outro terminal, faça várias requisições:

```bash
for i in $(seq 1 10); do curl -s http://127.0.0.1:18084/api/health; echo; done
```

Os logs permitem observar as requisições passando pelas instâncias. O balanceamento é configurado em `frontend/nginx.conf` por meio do bloco `upstream flask_backends`.

**Resiliência de um backend:** com os serviços em funcionamento, pare uma única instância e teste novamente a saúde:

```bash
docker compose stop backend1
curl -i http://127.0.0.1:18084/api/health
docker compose start backend1
```

O outro backend deve continuar respondendo. Observação: uma **parada manual** por `docker compose stop` não é revertida automaticamente por `restart: unless-stopped`; a política se aplica a encerramentos inesperados de processos e reinícios do Docker.

**Persistência dos dados:** crie uma partida pela interface e consulte o banco:

```bash
docker compose exec postgres psql -U guess -d guess_game \
  -c 'SELECT game_id, attempts FROM game;'
```

Para conferir que os dados permanecem após a reinicialização do container do banco:

```bash
docker compose restart postgres
docker compose exec postgres psql -U guess -d guess_game \
  -c 'SELECT COUNT(*) AS total_partidas FROM game;'
```

O volume `pgdata` preserva os registros. Se o backend perder uma conexão previamente aberta durante o reinício do banco, reinicie os backends após o PostgreSQL estar saudável:

```bash
docker compose restart backend1 backend2
```

## 5. Atualização e manutenção

As versões ficam centralizadas em `.env` (modelo em `.env.example`), permitindo atualizar cada componente sem alterar o código da aplicação.

| Componente | Variável | Versão inicial |
|---|---|---|
| Python — backend | `PYTHON_VERSION` | `3.12` |
| Node — etapa de build do React | `NODE_VERSION` | `18.17.0` |
| NGINX — frontend | `NGINX_VERSION` | `1.27-alpine` |
| PostgreSQL | `POSTGRES_VERSION` | `16-alpine` |
| Tag da imagem construída do backend | `BACKEND_VERSION` | `1.0` |
| Tag da imagem construída do frontend | `FRONTEND_VERSION` | `1.0` |

Depois de ajustar as variáveis desejadas em `.env`, recrie **somente os serviços envolvidos**:

```bash
# Atualizar backend (ambas as instâncias)
docker compose up -d --build backend1 backend2

# Atualizar frontend (build React + NGINX)
docker compose up -d --build frontend

# Atualizar a imagem PostgreSQL dentro da mesma versão principal
docker compose pull postgres
docker compose up -d postgres
```

O frontend é compilado na construção da imagem; alterar `NODE_VERSION`, `NGINX_VERSION` ou os fontes exige novo build. As tags `BACKEND_VERSION` e `FRONTEND_VERSION` identificam as imagens produzidas localmente.

**Cuidados:** uma atualização de versão principal do PostgreSQL, por exemplo de 16 para 17, **não** é feita apenas trocando a tag: requer backup e migração dos dados. Após recriar os backends, caso o NGINX mantenha endereços anteriores, use `docker compose restart frontend` para atualizar a resolução dos nomes.

**Inspeção e encerramento:**

```bash
docker compose logs --tail=80 frontend backend1 backend2 postgres
docker compose down
```

`docker compose down` remove os containers e as redes do projeto, mas **mantém o volume**. Para preservar partidas, **não execute `docker compose down -v`**.

## 6. Evidências de funcionamento

As imagens abaixo registram um teste funcional realizado com o aplicativo: navegação, criação de partida, validação de tentativas e conclusão do jogo. Elas **não substituem** os testes de balanceamento, reinício e persistência descritos na seção anterior.

| Página inicial | Criação de partida |
|:---:|:---:|
| ![Tela inicial do Guess Game](docs/screenshots/01.png) | ![Partida criada com identificação de jogo](docs/screenshots/02.png) |

| Tentativa curta | Tentativa longa |
|:---:|:---:|
| ![Validação de tentativa curta](docs/screenshots/03.png) | ![Validação de tentativa longa](docs/screenshots/04.png) |

| Feedback da tentativa | Partida concluída |
|:---:|:---:|
| ![Feedback sobre letras em posições corretas](docs/screenshots/05.png) | ![Resultado final com acerto da palavra](docs/screenshots/06.png) |

---

**Projeto de referência:** [fams/guess_game](https://github.com/fams/guess_game). Esta entrega concentra-se na infraestrutura Docker, respeitando as versões recomendadas e preservando os arquivos-fonte da aplicação.
