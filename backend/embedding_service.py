import math
import os

import httpx

EMBED_URL = os.getenv("OLLAMA_EMBED_URL", "http://127.0.0.1:11434/api/embed")
EMBEDDING_MODEL = "bge-m3"
EMBEDDING_DIMENSION = 1024


async def generate_embeddings(texts: list[str]) -> list[list[float]]:
    async with httpx.AsyncClient(timeout=120.0) as client:
        response = await client.post(
            EMBED_URL,
            json={"model": EMBEDDING_MODEL, "input": texts, "truncate": False},
        )
        response.raise_for_status()

    try:
        vectors = response.json()["embeddings"]
        valid = len(vectors) == len(texts) and all(
            len(vector) == EMBEDDING_DIMENSION
            and all(type(value) in (float, int) and math.isfinite(value) for value in vector)
            and any(vector)
            for vector in vectors
        )
    except (KeyError, TypeError, ValueError, OverflowError) as error:
        raise httpx.HTTPError("Réponse d’embedding invalide") from error

    if not valid:
        raise httpx.HTTPError("Vecteurs BGE-M3 invalides")
    return vectors
