from typing import Literal

import httpx
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from postgrest.exceptions import APIError

from ollama_service import generate_answer
from rag_service import build_context, format_sources, retrieve_documents
from supabase_service import RagConfigurationError

app = FastAPI(title="EMSI Connect AI API")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", "http://127.0.0.1:3000"],
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type"],
)


class ChatMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=8000)


class ChatRequest(BaseModel):
    messages: list[ChatMessage] = Field(min_length=1, max_length=30)


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/chat")
async def chat(request: ChatRequest) -> dict[str, str]:
    last = request.messages[-1]
    if last.role != "user" or not last.content.strip():
        raise HTTPException(400, "Question utilisateur attendue")
    try:
        tokens = last.content.strip().split(maxsplit=1)
        if tokens[0].casefold() == "@emsi":
            if len(tokens) == 1:
                raise HTTPException(400, "Question documentaire manquante")
            question = tokens[1]
            passages = await retrieve_documents(question)
            if not passages:
                return {"answer": "Aucun passage pertinent trouvé dans les documents indexés."}
            answer = await generate_answer(
                [{"role": "user", "content": question}],
                context=build_context(passages),
            )
            answer += "\n\n" + format_sources(passages)
        else:
            answer = await generate_answer([message.model_dump() for message in request.messages])
    except RagConfigurationError as error:
        raise HTTPException(503, "Configuration Supabase du RAG manquante") from error
    except APIError as error:
        raise HTTPException(502, "Recherche documentaire Supabase indisponible") from error
    except httpx.TimeoutException as error:
        raise HTTPException(504, "Temps de traitement dépassé") from error
    except httpx.ConnectError as error:
        raise HTTPException(503, "Service indisponible") from error
    except httpx.HTTPError as error:
        raise HTTPException(502, "Erreur de communication avec le service IA ou Supabase") from error
    return {"answer": answer}
