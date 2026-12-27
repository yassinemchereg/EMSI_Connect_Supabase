import argparse
import asyncio
import time

from rag_service import MATCH_COUNT, MATCH_THRESHOLD, retrieve_documents


async def search(question: str, count: int, threshold: float) -> None:
    started = time.perf_counter()
    passages = await retrieve_documents(question, match_count=count, threshold=threshold)
    for passage in passages:
        print(f"\n{passage['source']} p. {passage['page_number']} ({passage['similarity']:.3f})")
        print(passage["content"])
    if not passages:
        print("Aucun passage pertinent.")
    print(f"\nTemps de recherche : {time.perf_counter() - started:.2f} s")


def main() -> None:
    parser = argparse.ArgumentParser(description="Teste la recherche documentaire du TP8.")
    parser.add_argument("question", nargs="?")
    parser.add_argument("--count", type=int, default=MATCH_COUNT)
    parser.add_argument("--threshold", type=float, default=MATCH_THRESHOLD)
    args = parser.parse_args()
    question = (args.question or input("Votre question : ")).strip()
    if not question or args.count < 1 or not -1 <= args.threshold <= 1:
        parser.error("Question, nombre de passages ou seuil invalide.")
    asyncio.run(search(question, args.count, args.threshold))


if __name__ == "__main__":
    main()
