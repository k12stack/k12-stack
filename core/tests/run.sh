#!/usr/bin/env bash
# Runs SQL tests, each file in its own throwaway Postgres database, several at a time.
# Usage:
#   core/tests/run.sh                                   # every test file
#   core/tests/run.sh stacks/finance/tests/*.test.sql   # just the stack you touched
#   core/tests/run.sh --save-times                      # and keep how long each took (core/tests/sql-times.json)
# SQL_TEST_JOBS sets how many run at once (one per processor, up to eight); SQL_TEST_SHARD=2/4 runs the second quarter.
# Needs Node, and psql, createdb and dropdb pointed at a Postgres 16 server (set PGHOST/PGUSER etc. as needed).
# How it works is at the top of core/tests/run.mjs.
set -euo pipefail
cd "$(dirname "$0")/../.."
exec node core/tests/run.mjs "$@"
