"""Teste pelo frontend. Usa apenas a biblioteca padrão do Python 3."""
import json
import os
import re
import sys
from urllib.request import Request, urlopen

base = os.environ.get("URL", "http://127.0.0.1:18084").rstrip("/")


def consultar(rota, dados=None):
    corpo = None if dados is None else json.dumps(dados).encode()
    req = Request(base + rota, data=corpo, headers={"Content-Type": "application/json"})
    with urlopen(req, timeout=10) as resposta:
        return resposta.read()


def testar():
    if b'id="root"' not in consultar("/"):
        raise RuntimeError("HTML do React ausente")
    if json.loads(consultar("/api/health")).get("status") != "ok":
        raise RuntimeError("API indisponível")
    jogo = (sys.argv[1] if len(sys.argv) > 1 else
            json.loads(consultar("/api/create", {"password": "nuvem"}))["game_id"])
    if not re.fullmatch("[A-Za-z0-9]{8}", jogo):
        raise ValueError("ID inválido")
    for palpite, esperado in [("a", "Incorrect"), ("nuvem", "Correct")]:
        resultado = json.loads(consultar("/api/guess/" + jogo, {"guess": palpite}))
        if not resultado["result"].startswith(esperado):
            raise RuntimeError(resultado)
    print("OK | React, API e palpites | ID =", jogo)


if __name__ == "__main__":
    testar()
