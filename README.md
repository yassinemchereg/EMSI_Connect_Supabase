<div align="center">

# EMSI Connect

**Track coursework, save conversations, and ask questions about the EMSI brochure.**

![Flutter Web](https://img.shields.io/badge/Flutter_Web-02569B?style=flat-square&logo=flutter&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-12644D?style=flat-square&logo=supabase&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-00796B?style=flat-square&logo=fastapi&logoColor=white)
![Ollama](https://img.shields.io/badge/Ollama-20252B?style=flat-square&logo=ollama&logoColor=white)
![pgvector](https://img.shields.io/badge/pgvector-336791?style=flat-square&logo=postgresql&logoColor=white)

[Try the assistant](#try-the-assistant) · [Architecture](#architecture) · [Quick start](#quick-start) · [AI setup](#ai-setup) · [Troubleshooting](#troubleshooting)

</div>

EMSI Connect is a French-language Flutter Web app for students. Sign in to manage a personal task list, pick up a previous conversation, or check what the school brochure says about a program. The assistant runs locally through Ollama and can show which PDF pages it consulted.

## Try the assistant

Open **Assistant IA** from the home screen, create a conversation, and give it a title. The first word of your message selects how the assistant answers.

| Send this message | What happens |
| --- | --- |
| `Explique-moi les arbres binaires avec un exemple.` | The local model answers in French using the conversation history. |
| `@emsi Quelles filières sont proposées à l’EMSI ?` | The backend searches the indexed documents and sends the matching passages to the model. The reply lists the pages consulted. |

If no passage meets the similarity threshold, the app displays *« Aucun passage pertinent trouvé dans les documents indexés. »* You can check the cited pages against the [included EMSI brochure](backend/documents/Brochure-EMSI.pdf).

## Architecture

```mermaid
flowchart LR
    Web["Flutter Web · Riverpod"] -->|Sign in| Auth["Supabase Auth"]
    Web <-->|Tasks and chat history| DB["PostgreSQL · Realtime"]
    Web -->|POST /chat| API["FastAPI"]
    API -->|Generate a reply| Q["Ollama · Qwen 2.5"]
    API -->|@emsi question| B["Ollama · BGE-M3"]
    B -->|Query vector| V["Supabase · pgvector"]
    V -->|Matching passages| API
    PDF["PDF ingestion"] -->|Page text| B
```

- **Tasks** · Add, edit, complete, or delete tasks in **Mes tâches**. Supabase Realtime keeps open sessions in sync.
- **Conversations** · Supabase stores chat threads and messages. Row-level security policies scope tasks and conversations to their owners.
- **Document search** · The [indexer](backend/ingest_documents.py) splits text by page and stores 1,024-dimensional embeddings. For each `@emsi` question, the [retriever](backend/rag_service.py) keeps up to five passages with a similarity score of at least 0.45.

## Quick start

You can run sign-in and task management without installing Python or Ollama. The commands below use PowerShell.

### 1. Get the Flutter app

Use Git, Chrome, and a Flutter SDK with Dart compatible with [`pubspec.yaml`](pubspec.yaml) (`^3.13.5`).

```powershell
git clone https://github.com/yassinemchereg/EMSI_Connect_Supabase.git
cd EMSI_Connect_Supabase
flutter pub get
```

### 2. Configure your own Supabase project

Enable email authentication. In the Supabase SQL Editor, run the scripts in order.

| Script | Creates |
| --- | --- |
| [01_tasks.sql](supabase/01_tasks.sql) | Personal tasks, access policies, and Realtime updates |
| [02_conversations.sql](supabase/02_conversations.sql) | Conversations, messages, and ownership policies |
| [03_rag.sql](supabase/03_rag.sql) | Vector storage and search functions for document chat. Optional until AI setup. |

### 3. Launch in Chrome

From the repository root, replace both placeholders with your own project values. Use port **3000** so the browser origin matches the FastAPI configuration.

```powershell
flutter run -d chrome --web-port=3000 --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Create an account, confirm your email if prompted, and sign in. Open **Mes tâches** and add a task. Reload the page to check that it persists.

## AI setup

Use Python 3.11 or 3.12 and a running local Ollama instance. Run [03_rag.sql](supabase/03_rag.sql) before indexing the brochure.

> [!IMPORTANT]
> Keep the Supabase service-role key in `backend/.env` only. Flutter Web exposes its build configuration to the browser. The current FastAPI chat endpoint does not verify a user session, so keep it on localhost and index only documents intended for everyone using the assistant.

### 1. Prepare the backend

Open a second PowerShell terminal at the repository root. The final command creates the local configuration file on first setup.

```powershell
ollama pull qwen2.5:1.5b
ollama pull bge-m3
cd backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
if (!(Test-Path .env)) { Copy-Item .env.example .env }
```

Edit `backend/.env` and set `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` for the same project you used in Flutter.

### 2. Index, check, and serve

Run these commands from `backend/`. The first indexes the bundled brochure. The second prints matching passages, page numbers, and scores so you can inspect retrieval before starting the API.

```powershell
.\.venv\Scripts\python.exe ingest_documents.py
.\.venv\Scripts\python.exe test_rag.py "Quelles filières sont proposées à l’EMSI ?"
.\.venv\Scripts\python.exe -m uvicorn main:app --host 127.0.0.1 --port 8000
```

Open [the health endpoint](http://127.0.0.1:8000/health) and look for `{"status":"ok"}`. Return to Flutter and [try both chat modes](#try-the-assistant).

<details>
<summary><strong>Index another PDF</strong></summary>

From `backend/`, pass the path to a PDF with selectable text.

```powershell
.\.venv\Scripts\python.exe ingest_documents.py ".\documents\Guide.pdf"
```

The filename identifies the source. Indexing a file with the same name replaces its previous passages. Use distinct names to keep multiple documents searchable.

</details>

## Troubleshooting

| Symptom | First check |
| --- | --- |
| “Configuration Supabase manquante” | Restart Flutter with both `--dart-define` values from step 3. |
| Tasks load but changes do not appear live | Check that `tasks` belongs to the `supabase_realtime` publication. |
| Chat cannot reach the server | Check the health endpoint and confirm Flutter is running on port 3000. |
| Regular chat works but `@emsi` fails | Check `backend/.env`, the vector SQL script, and the output of `test_rag.py`. |

---

Built as a student project at **École Marocaine des Sciences de l’Ingénieur (EMSI)**.
