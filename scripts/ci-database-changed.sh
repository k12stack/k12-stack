#!/usr/bin/env bash
# Tells the tests workflow whether the SQL tests need to run for this change (.github/workflows/test.yml).
# They build a database from every migration for each test file, which takes the better part of an hour, so a change
# that cannot alter their result skips them. Writes run=true or run=false to $GITHUB_OUTPUT and says why.
#
# What the SQL tests read: every .sql file (migrations, seeds, the tests and their fixtures), core/tests/run.sh,
# scripts/load-demo.sh (sandbox_full_demo) and supabase/functions (service_calls). A change to any of those runs them.
#
# Compared with what:
#   pull request  the branch it is headed for (the first parent of the merge commit GitHub builds)
#   push to main  the release branch, which is the last commit where every test passed on main. So a red database
#                 test on main is run again on every push until it is fixed, and release never moves past one.
#   anything else (started by hand, or a comparison that cannot be made) runs them. When in doubt, they run.
set -uo pipefail
reads='(\.sql$|^core/tests/run\.sh$|^scripts/load-demo\.sh$|^supabase/functions/)'
answer() { echo "run=$1" >> "${GITHUB_OUTPUT:-/dev/stdout}"; echo "$2"; exit 0; }

case "${GITHUB_EVENT_NAME:-}" in
  pull_request)
    git rev-parse -q --verify 'HEAD^2' >/dev/null || answer true "This is not a pull request's merge commit, so the SQL tests run."
    base='HEAD^1'; against="the pull request's base branch" ;;
  push)
    git fetch -q --no-tags --depth=1 origin '+refs/heads/release:refs/remotes/origin/release' 2>/dev/null \
      || answer true "There is no release branch to compare with, so the SQL tests run."
    base='origin/release'; against='release, the last commit that passed every test' ;;
  *) answer true "Started by hand, so the SQL tests run." ;;
esac

files=$(git diff --name-only "$base" HEAD) || answer true "The change could not be compared with $against, so the SQL tests run."
hits=$(printf '%s\n' "$files" | grep -E "$reads" || true)
[ -z "$hits" ] && answer false "Nothing the SQL tests read differs from $against. They are skipped."
echo "Differs from $against:"; printf '%s\n' "$hits" | head -20 | sed 's/^/  /'
answer true "The SQL tests run."
