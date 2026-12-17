#!/usr/bin/env bash
# Dedicated empty local test DB. No AdMob or Supabase cloud network.
set -euo pipefail
: "${PGHOST:?Use a loopback/socket host}"
: "${PGDATABASE:?Use an empty local krovovi_qa_ads database}"
case "$PGDATABASE" in krovovi_qa_ads*) ;; *) echo "Refusing non-QA database"; exit 2;; esac
case "$PGHOST" in /*|localhost|127.0.0.1) ;; *) echo "Refusing non-local host"; exit 2;; esac
cd "$(dirname "$0")/../.."
psql -X -v ON_ERROR_STOP=1 -f tools/backend/qa_bootstrap.sql
for f in supabase/migrations/*.sql; do psql -X -v ON_ERROR_STOP=1 -f "$f"; done
node --test --test-concurrency=1 tools/backend/ad_sandbox.test.mjs tools/backend/purchase_qa.test.mjs
