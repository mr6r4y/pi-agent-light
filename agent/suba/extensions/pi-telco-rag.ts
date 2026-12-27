// Standalone, profile-scoped companion; load local-rag-v1 before this file.
// This absolute import must match the RAG provider selected in pi-telco.md.
// It registers only initialization/verification hooks, not another RAG provider.
import { createRagDatabaseCompanion } from "/root/local-rag-v1/rag-companion.ts";

export default createRagDatabaseCompanion("telco");
