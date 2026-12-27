import argparse
import asyncio
import time
from pathlib import Path

import pymupdf

from embedding_service import generate_embeddings
from supabase_service import get_supabase

DEFAULT_PDF = Path(__file__).parent / "documents" / "Brochure-EMSI.pdf"
BATCH_SIZE = 8


def split_text(text: str, size: int, overlap: int) -> list[str]:
    chunks = []
    for start in range(0, len(text), size - overlap):
        chunks.append(text[start:start + size])
        if start + size >= len(text):
            break
    return chunks


async def index_pdf(pdf: Path, size: int, overlap: int) -> None:
    started = time.perf_counter()
    records = []

    with pymupdf.open(pdf) as document:
        for number, page in enumerate(document, start=1):
            text = " ".join(page.get_text(sort=True).split())
            records.extend(
                {"page_number": number, "content": chunk}
                for chunk in split_text(text, size, overlap)
            )
    if not records:
        raise ValueError("Aucun texte extrait du PDF.")

    supabase = get_supabase()
    for start in range(0, len(records), BATCH_SIZE):
        batch = records[start:start + BATCH_SIZE]
        vectors = await generate_embeddings([record["content"] for record in batch])
        for record, vector in zip(batch, vectors, strict=True):
            record["embedding"] = vector
        print(f"Fragments vectorisés : {start + len(batch)}/{len(records)}", flush=True)

    result = supabase.rpc(
        "replace_document_chunks",
        {"document_source": pdf.name, "chunks": records},
    ).execute()
    print(f"{result.data} fragments indexés en {time.perf_counter() - started:.2f} s.")


def main() -> None:
    parser = argparse.ArgumentParser(description="Indexe un PDF avec BGE-M3 et Supabase.")
    parser.add_argument("pdf", type=Path, nargs="?", default=DEFAULT_PDF)
    parser.add_argument("--size", type=int, default=800)
    parser.add_argument("--overlap", type=int, default=150)
    args = parser.parse_args()

    if not 0 <= args.overlap < args.size:
        parser.error("Le recouvrement doit être positif ou nul et inférieur à la taille.")
    if not args.pdf.is_file():
        parser.error(f"PDF introuvable : {args.pdf}")

    asyncio.run(index_pdf(args.pdf, args.size, args.overlap))


if __name__ == "__main__":
    main()
