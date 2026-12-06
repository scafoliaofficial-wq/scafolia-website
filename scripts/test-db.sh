#!/usr/bin/env bash
# QA-02: run the database test suites against a DEV Supabase project.
#
#   export DATABASE_URL='postgresql://postgres:<password>@db.<ref>.supabase.co:5432/postgres'
#   export DB_TEST_TARGET=dev          # confirms this is NOT the production project
#   scripts/test-db.sh
#
# Optional: also run the confirm_order concurrency test by setting
#   SUPABASE_URL, SUPABASE_ANON_KEY, ADMIN_EMAIL, ADMIN_PASSWORD
#
# Needs `psql` (PostgreSQL client) on PATH. Each SQL suite runs in one
# transaction that ends in ROLLBACK, so it leaves no data behind, but it still
# must never be pointed at production.
#
# Exit code: 0 = every suite passed, 1 = a suite failed, 2 = bad setup.
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(dirname "$here")"

if ! command -v psql >/dev/null 2>&1; then
  echo "error: psql not found. Install the PostgreSQL client tools." >&2
  exit 2
fi
if [ -z "${DATABASE_URL:-}" ]; then
  echo "error: set DATABASE_URL to the DEV project's connection string (Dashboard > Connect)." >&2
  exit 2
fi
if [ "${DB_TEST_TARGET:-}" != "dev" ]; then
  echo "error: set DB_TEST_TARGET=dev to confirm this is not the production database." >&2
  exit 2
fi

# Show where we are connecting, without the password.
echo "Database: $(printf '%s' "$DATABASE_URL" | sed -E 's#(://[^:/@]+):[^@]*@#\1:***@#')"

failed=0

# run_suite <file> <text that must appear when every assert passed>
run_suite() {
  local file="$1" expect="$2" out status
  echo
  echo "== $(basename "$file")"
  out="$(psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 -f "$file" 2>&1)"
  status=$?
  printf '%s\n' "$out"
  if [ $status -ne 0 ]; then
    echo "FAIL: $(basename "$file") stopped with an error (psql exit $status)"
    failed=1
  elif ! printf '%s' "$out" | grep -q "$expect"; then
    echo "FAIL: $(basename "$file") finished without the expected '$expect' notice"
    failed=1
  else
    echo "PASS: $(basename "$file")"
  fi
}

run_suite "$root/supabase/tests/rls.sql" "RLS tests passed"
run_suite "$root/supabase/tests/analytics.sql" "analytics tests passed"

if [ -n "${SUPABASE_URL:-}" ] && [ -n "${SUPABASE_ANON_KEY:-}" ] && [ -n "${ADMIN_EMAIL:-}" ] && [ -n "${ADMIN_PASSWORD:-}" ]; then
  py="$(command -v python3 || command -v python || true)"
  if [ -z "$py" ]; then
    echo "FAIL: concurrency test needs python"
    failed=1
  else
    echo
    echo "== concurrency_test.py"
    if "$py" -I "$root/scripts/concurrency_test.py"; then
      echo "PASS: concurrency_test.py"
    else
      echo "FAIL: concurrency_test.py"
      failed=1
    fi
  fi
else
  echo
  echo "skipped: concurrency_test.py (set SUPABASE_URL, SUPABASE_ANON_KEY, ADMIN_EMAIL, ADMIN_PASSWORD to run it)"
fi

echo
if [ $failed -eq 0 ]; then
  echo "ALL DATABASE TESTS PASSED"
  exit 0
fi
echo "DATABASE TESTS FAILED"
exit 1
