# Work order: a Dashboard for every employee, tied to goals

Opened 2026-12-22 on the owner's words: "I need KPI measures for dashboards for all employees. I can't have the
dashboards blank. They need to tie to their goals. Chiefs may have KPI's across their multiple departments but no more
than 9 or 10." Design: `docs/design/goal-dashboards.md`. Held, on top of the End access work.

## Built

| What | Where |
|---|---|
| Goals, targets, measures, the starting sets and the two calls behind the screens | 0380 |
| Measures: facilities, technology, rentals, projects, energy, buses, safety | 0381 |
| Measures: finance, purchasing, payroll, hiring, substitutes, planning, grants, board, records requests, communications, legal, setup, and the ones every employee has | 0382 |
| Measures: attendance, student office, classrooms, educator growth | 0383 |
| A signed thank-you: the table, who may send one, and the note that tells the person | 0384 |
| Dashboard, a measure's detail, choosing measures, goals and targets, thank-yous | Website `app/me/dash.js`; iPhone `DashboardViews.swift` |
| Sample goals, targets and eight weeks of history | `supabase/seed/demo_goals.sql` |

Before: 81 of the 90 demo staff with a sign-in opened a blank Dashboard. After: every one has at least three measures, and
chiefs and the superintendent have nine.

## Defaults taken, the owner's to change
Listed with the reason in the design. The main ones: a person's own numbers are theirs alone; nothing personal is
stored; own numbers are never red; four, six and nine to start; the Director, the chief or the superintendent sets
goals and targets.

## The four places that move together

| Place | What it needs |
|---|---|
| The app | In this pull request, website and iPhone, then one signed build |
| The demo | `demo_goals.sql`. It adds records and also removes some sample absences, so attendance reads like a real school's |
| The wiki | A Dashboard page and a Goals and targets page, after the release |
| The website (k12stack.org) | A line in the app section, after the release |

## Not tested
On a real phone, or in a real district.
