import asyncio
import json
from typing import TypedDict

from embedding_service import generate_embeddings
from supabase_service import get_supabase

MATCH_COUNT = 5
MATCH_THRESHOLD = 0.45


class Passage(TypedDict):
    source: str
    page_number: int
    content: str
    similarity: float


async def retrieve_documents(
    question: str, *, match_count: int = MATCH_COUNT, threshold: float = MATCH_THRESHOLD
) -> list[Passage]:
    supabase = get_supabase()
    (embedding,) = await generate_embeddings([question])

    def search() -> list[Passage]:
        result = supabase.rpc(
            "match_documents",
            {"query_embedding": embedding, "match_count": match_count},
        ).execute()
        return result.data or []

    passages = await asyncio.to_thread(search)
    return [passage for passage in passages if passage["similarity"] >= threshold]


def build_context(passages: list[Passage]) -> str:
    return json.dumps(
        [
            {
                "document": passage["source"],
                "page": passage["page_number"],
                "texte": passage["content"],
            }
            for passage in passages
        ],
        ensure_ascii=False,
    )


def format_sources(passages: list[Passage]) -> str:
    pages_by_source: dict[str, set[int]] = {}
    for passage in passages:
        pages_by_source.setdefault(passage["source"], set()).add(passage["page_number"])

    return "\n".join(
        f"Pages consultées ({source}) : {', '.join(map(str, sorted(pages)))}"
        for source, pages in pages_by_source.items()
    )
