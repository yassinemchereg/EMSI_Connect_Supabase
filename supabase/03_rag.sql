BEGIN;

CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS vector WITH SCHEMA extensions;

CREATE TABLE IF NOT EXISTS public.document_chunks (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source TEXT NOT NULL,
    page_number INTEGER NOT NULL CHECK (page_number > 0),
    content TEXT NOT NULL,
    embedding extensions.vector(1024) NOT NULL
);

ALTER TABLE public.document_chunks ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.document_chunks FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.document_chunks TO service_role;

CREATE OR REPLACE FUNCTION public.match_documents(
    query_embedding extensions.vector(1024),
    match_count INTEGER DEFAULT 5
)
RETURNS TABLE (
    source TEXT,
    page_number INTEGER,
    content TEXT,
    similarity DOUBLE PRECISION
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path = public, extensions
AS $$
    SELECT
        d.source,
        d.page_number,
        d.content,
        1 - (d.embedding <=> query_embedding) AS similarity
    FROM public.document_chunks AS d
    ORDER BY d.embedding <=> query_embedding, d.id
    LIMIT match_count;
$$;

REVOKE EXECUTE ON FUNCTION public.match_documents(extensions.vector, INTEGER)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.match_documents(extensions.vector, INTEGER)
TO service_role;

CREATE OR REPLACE FUNCTION public.replace_document_chunks(
    document_source TEXT,
    chunks JSONB
)
RETURNS INTEGER
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = public, extensions
AS $$
DECLARE
    inserted_count INTEGER;
BEGIN
    IF document_source IS NULL OR btrim(document_source) = '' THEN
        RAISE EXCEPTION 'Document source is required';
    END IF;
    IF chunks IS NULL OR jsonb_typeof(chunks) <> 'array' THEN
        RAISE EXCEPTION 'Chunks must be an array';
    END IF;
    IF jsonb_array_length(chunks) = 0 THEN
        RAISE EXCEPTION 'Chunks must not be empty';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtextextended(document_source, 0));
    DELETE FROM public.document_chunks WHERE source = document_source;

    INSERT INTO public.document_chunks (source, page_number, content, embedding)
    SELECT document_source, chunk.page_number, chunk.content,
           (chunk.embedding::text)::extensions.vector(1024)
    FROM jsonb_to_recordset(chunks) AS chunk(page_number INTEGER, content TEXT, embedding JSONB);
    GET DIAGNOSTICS inserted_count = ROW_COUNT;
    RETURN inserted_count;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.replace_document_chunks(TEXT, JSONB)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.replace_document_chunks(TEXT, JSONB)
TO service_role;

COMMIT;

