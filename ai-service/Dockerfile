# AI service image (Railway uses it automatically when it finds a Dockerfile
# in the service Root Directory: /ai-service)
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Dependencies first (cached between builds when only the code changes)
COPY requirements.txt .
RUN pip install -r requirements.txt

COPY app ./app

# Railway gives the port in $PORT (8000 when run locally)
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000}"]
