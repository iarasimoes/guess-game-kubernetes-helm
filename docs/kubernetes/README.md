# Guess Game no k3d • Evidências de 22/12/2026

[Voltar ao guia de execução](../../README.md)

## 1. Instalação na OVA

O cluster lab ficou com um servidor e dois agentes em estado Ready. O comando kubectl top nodes mostrou métricas dos três nós. O Helm registrou a revisão 1 da release jogo no namespace guess-game.

![Nós e consumo do cluster lab](01.png)

![Release jogo com status deployed](02.png)

## 2. Jogo no navegador

Na mesma partida, o jogo distinguiu um palpite curto de um longo. O teste automatizado da seção 4 confere também o acerto. Foram selecionadas telas que preservam a palavra escolhida.

| Palpite curto | Palpite longo |
|---|---|
| ![Mensagem de palpite curto](04.webp) | ![Mensagem de palpite longo](05.webp) |

## 3. Escalonamento do backend

A medição inicial foi de 1% da CPU solicitada, com meta de 60% e duas réplicas. O histórico do HPA registra a sequência **2 → 3 → 5 → 3 → 2**. As duas decisões de aumento ocorreram com 15 segundos de intervalo. O controlador reduziu as réplicas quando as métricas ficaram abaixo da meta.

![Duas réplicas em repouso](09.png)

![Eventos SuccessfulRescale e retorno ao mínimo](11.png)

## 4. Reposição de uma réplica e teste funcional

O ReplicaSet criou o pod de final sc2rr após a remoção do pod de final 9h4z5. O segundo pod, de final gccf6, permaneceu ativo. Houve avisos transitórios de prontidão durante a troca. A verificação posterior mostrou dois backends prontos e confirmou a comunicação pelo frontend, a criação da partida e os palpites. O teste comprova a recuperação posterior, sem medir continuidade durante a troca.

![Eventos e novo pod em execução](12.png)

![Verificação pelo frontend, PVC Bound e HPA com duas réplicas](13.png)

## 5. Persistência

O teste de 22/12/2026 criou uma partida pelo frontend, removeu o pod postgres-0 e aguardou a criação do substituto. Após renovar as conexões do Flask com um reinício do Deployment, o teste consultou a partida original e validou um erro e um acerto.

| Identificador | Antes | Depois |
|---|---|---|
| UID do pod (prefixo) | `46ca` | `c0b3` |
| UID do PVC (prefixo) | `c33d575c` | `c33d575c` |
| Partida | Mesmo ID | Recuperada com sucesso |

O pod mudou e o volume permaneceu vinculado. O teste cobre a recriação do pod no cluster existente. A remoção do nó ou do cluster pode apagar os dados locais.

![Resultado da recuperação da partida após a troca do pod PostgreSQL](14.png)
