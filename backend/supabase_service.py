import os
from functools import lru_cache
from pathlib import Path

from dotenv import load_dotenv
from supabase import Client, create_client


class RagConfigurationError(RuntimeError):
    pass


@lru_cache(maxsize=1)
def get_supabase() -> Client:
    load_dotenv(Path(__file__).with_name(".env"))
    url = os.getenv("SUPABASE_URL", "").strip()
    key = os.getenv("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not url or not key:
        raise RagConfigurationError("Configuration Supabase du RAG manquante")
    return create_client(url, key)
