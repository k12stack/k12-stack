#!/usr/bin/env bash
# Loads the demo district (synthetic data, demo logins on) into a database that has every migration.
# Demo projects and test databases only: never run this in a real district.
# Usage: scripts/load-demo.sh <database or connection string> [file.sql ...]
#        scripts/load-demo.sh --from-empty <database or connection string>
# With no files, all of them, in order. With files, only those (local work and tests).
#
# --from-empty is how a server that people use gets new samples: the original demo district is emptied, every file is loaded
# again, and today's demo starts over from it, in one transaction. If a file fails, nothing has changed. Loading only what is
# new left its dates weeks ahead of the rest, because the nightly copy moves every date by the same number of weeks (0730).
# Until it ends, visitors read the demo they had, and a change one of them makes may be refused.
set -euo pipefail
fresh=; [ "${1:-}" = "--from-empty" ] && { fresh=1; shift; }
export PGTZ="${PGTZ:-America/Chicago}"   # "at 8:00" in a sample is 8:00 where the district is, whatever the machine is set to
db="${1:?database name or connection string}"
root="$(cd "$(dirname "$0")/.." && pwd)"
all="demo.sql demo_it.sql demo_it_network.sql demo_it_cyber.sql demo_hiring.sql demo_campus.sql demo_students.sql demo_learning.sql demo_sis.sql demo_student_record.sql demo_staff_courses.sql demo_learning_screens.sql demo_classroom.sql demo_everyday_grading.sql demo_comms.sql demo_payroll.sql demo_business_screens.sql demo_energy.sql demo_governance.sql demo_public_information.sql demo_elevate.sql demo_elevate_screens.sql demo_planning.sql demo_signatures.sql demo_signature_todos.sql demo_transportation.sql demo_safety.sql demo_cleanliness.sql demo_procedures.sql demo_work_orders.sql demo_tickets.sql demo_facility_rentals_screens.sql demo_contracts.sql demo_time_off.sql demo_time_pay.sql demo_leaving.sql demo_architects.sql demo_help_desk.sql demo_board_desk.sql demo_grants_plans.sql demo_attendance_follow_up.sql demo_assets_checks.sql demo_records_release.sql demo_rentals_transfers.sql demo_counsel.sql demo_forms.sql demo_checkout.sql demo_order_lines.sql demo_goals.sql demo_forecast.sql demo_sites.sql demo_capital.sql demo_areas.sql demo_bids.sql demo_family.sql demo_hr_group.sql demo_office_files.sql demo_accessible_spanish.sql demo_groups_and_behind.sql demo_class_notices.sql demo_student_system.sql demo_district_tests.sql demo_young_children.sql demo_outside_tools.sql demo_benefits.sql demo_vendors.sql demo_record_notice.sql demo_repairs.sql demo_new_hires.sql demo_day_times.sql"
only=" ${*:2} "
for x in "${@:2}"; do case " $all " in *" $x "*) ;; *) echo "There is no demo file $x."; exit 1 ;; esac; done
tidy() { psql -X -q -v ON_ERROR_STOP=1 -d "$db" -c "vacuum (analyze, skip_locked)" >/dev/null 2>&1 || echo "The tables were not tidied; the database will do it by itself."; }
if [ -n "$fresh" ]; then
  [ $# -eq 1 ] || { echo "From empty loads every file."; exit 1; }
  {
    echo "begin; set local statement_timeout = '10min'; select ops.empty_demo();"
    for f in $all; do
      echo "\\echo == $f"
      # One transaction, so a file's own begin and commit are left out
      grep -viE '^[[:space:]]*(begin|commit)[[:space:]]*;[[:space:]]*(--.*)?$' "$root/supabase/seed/$f"
      # and what a file says "for this transaction" would otherwise reach the next one
      echo "reset role; select set_config(x, '', false) from unnest(array['request.jwt.claims', 'request.jwt.claim.sub', 'k12.org', 'k12.cloning', 'k12.sample', 'k12.reading', 'k12.load', 'k12.call_memo']) x;"
    done
    echo "select ops.reset_demo(); commit;"
  } | psql -X -q -v ON_ERROR_STOP=1 -d "$db" | grep '^==' || { echo "A file failed, so nothing was changed."; exit 1; }
  tidy
  echo "Demo district loaded from empty, and today's demo started over from it."
  exit 0
fi
for f in $all; do
  if [ $# -gt 1 ] && [[ "$only" != *" $f "* ]]; then continue; fi
  echo "== $f"
  psql -X -q -v ON_ERROR_STOP=1 -d "$db" -f "$root/supabase/seed/$f" >/dev/null
done
# Tidy the tables now. Left to itself the database does it over the next minutes, while visitors wait for their first screen.
tidy
echo "Demo district loaded."
