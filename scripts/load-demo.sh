#!/usr/bin/env bash
# Loads the demo district (synthetic data, demo logins on) into a database that has every migration.
# Demo projects and test databases only: never run this in a real district.
# Usage: scripts/load-demo.sh <database or connection string> [file.sql ...]
# With no files, all of them, in order. With files, only those: what a release added, without loading the rest again.
set -euo pipefail
export PGTZ="${PGTZ:-America/Chicago}"   # "at 8:00" in a sample is 8:00 where the district is, whatever the machine is set to
db="${1:?database name or connection string}"
root="$(cd "$(dirname "$0")/.." && pwd)"
all="demo.sql demo_it.sql demo_it_network.sql demo_it_cyber.sql demo_hiring.sql demo_campus.sql demo_students.sql demo_learning.sql demo_sis.sql demo_student_record.sql demo_staff_courses.sql demo_learning_screens.sql demo_classroom.sql demo_everyday_grading.sql demo_comms.sql demo_payroll.sql demo_business_screens.sql demo_energy.sql demo_governance.sql demo_public_information.sql demo_elevate.sql demo_elevate_screens.sql demo_planning.sql demo_signatures.sql demo_signature_todos.sql demo_transportation.sql demo_safety.sql demo_cleanliness.sql demo_procedures.sql demo_work_orders.sql demo_tickets.sql demo_facility_rentals_screens.sql demo_contracts.sql demo_time_off.sql demo_time_pay.sql demo_leaving.sql demo_architects.sql demo_help_desk.sql demo_board_desk.sql demo_grants_plans.sql demo_attendance_follow_up.sql demo_assets_checks.sql demo_records_release.sql demo_rentals_transfers.sql demo_counsel.sql demo_forms.sql demo_checkout.sql demo_order_lines.sql demo_goals.sql demo_forecast.sql demo_sites.sql demo_capital.sql demo_areas.sql demo_bids.sql demo_family.sql demo_hr_group.sql demo_office_files.sql demo_accessible_spanish.sql demo_groups_and_behind.sql demo_class_notices.sql demo_student_system.sql demo_district_tests.sql demo_young_children.sql demo_outside_tools.sql demo_benefits.sql demo_vendors.sql demo_day_times.sql"
only=" ${*:2} "
for x in "${@:2}"; do case " $all " in *" $x "*) ;; *) echo "There is no demo file $x."; exit 1 ;; esac; done
# Copies made ahead of time for visitors (0554) must not hold half of the new data, or the old
loading() { psql -X -q -v ON_ERROR_STOP=1 -d "$db" -c "do \$\$ begin if to_regprocedure('ops.demo_loading(boolean)') is not null then perform ops.demo_loading($1); end if; end \$\$" >/dev/null; }
loading true
for f in $all; do
  if [ $# -gt 1 ] && [[ "$only" != *" $f "* ]]; then continue; fi
  echo "== $f"
  psql -X -q -v ON_ERROR_STOP=1 -d "$db" -f "$root/supabase/seed/$f" >/dev/null
done
# Tidy the tables now. Left to itself the database does it over the next minutes, while visitors wait for their first screen.
psql -X -q -v ON_ERROR_STOP=1 -d "$db" -c "vacuum (analyze, skip_locked)" >/dev/null 2>&1 || echo "The tables were not tidied; the database will do it by itself."
loading false
echo "Demo district loaded."
