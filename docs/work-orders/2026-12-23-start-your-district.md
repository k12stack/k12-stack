# Work order: start your district, and the API

Asked for by the owner on December 22, 2026. Built overnight, held.

## Done

- Practice district from the demo, setup board, file matching, take back, lists out and answers back, API, on the website and the iPhone.
- Every stack run alone in a new district, and what broke fixed (0510 to 0534).
- Tests: `core/tests/start_a_district_demo.test.sql`, `core/tests/api_demo.test.sql`, `app/tests/setup-files.test.mjs`, `supabase/functions/api/api.test.mjs`.

## To release (each waits for the owner's typed yes)

1. Merge the joined branch (`setup/joined`), after bringing in the newest `core/joined`.
2. Apply 0500 to 0547 in order.
3. Deploy the `api` function.
4. Signed iPhone build.
5. Wiki and website lines below.

## Lines for the wiki and k12stack.org, for after the release

- Try the demo: "Start your district" gives you a private practice district for 7 days. Pick one stack or several.
- Your files: use the export you already have. CSV, Excel, Word or PDF, with any column names.
- Start with one stack: every stack works by itself. Add the rest later and nothing is lost.
- API: a System Architect can let another program read or send lists. It is off to start, and private details stay out.

## Not done

- On the website only: Planning downloads, the People and pay card, Technology's order number box.
- Two pairs of sheets overlap: Past courses and credits with Earlier final grades and credit, and the two improvement plan sheets.
- One page for the AI keys in the architect's settings.
- The ordinary demo still accepts a visitor's own file.
- A real iPhone, real district files, the live database, and the API on the live server are untested.
