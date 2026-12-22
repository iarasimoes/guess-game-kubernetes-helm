ARG PYTHON_VERSION=3.12
FROM python:${PYTHON_VERSION}-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY guess/ ./guess/
COPY repository/ ./repository/
COPY run.py ./run.py

EXPOSE 5000
# Nao executamos start-backend.sh: ele fixa localhost e senha no arquivo original.
# As credenciais sao recebidas pelas variaveis FLASK_DB_* do Compose.
CMD ["flask", "--app", "run:app", "run", "--host=0.0.0.0", "--port=5000"]
