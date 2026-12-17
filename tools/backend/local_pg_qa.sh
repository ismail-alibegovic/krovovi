#!/usr/bin/env bash
# Dedicated disposable database. Does not contact Supabase cloud.
set -euo pipefail
: "${PGHOST:?Set PGHOST to a local test socket directory or localhost}"
: "${PGDATABASE:?Set PGDATABASE to a new database beginning krovovi_qa}"
case "$PGDATABASE" in krovovi_qa*) ;; *) echo 'Refusing to touch a non-QA database'; exit 2;; esac
case "$PGHOST" in /*|localhost|127.0.0.1) ;; *) echo 'Refusing to touch a non-local database'; exit 2;; esac
cd "$(dirname "$0")/../.."
psql -X -v ON_ERROR_STOP=1 -f tools/backend/qa_bootstrap.sql
psql -X -v ON_ERROR_STOP=1 -f supabase/migrations/*_krovovi_online_core.sql
(cd tools/backend; npm test)
