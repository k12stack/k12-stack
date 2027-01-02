# Contributing to K12 Stack

K12 Stack is free, open-source custom software solutions for every aspect of K12 education that school districts own. It gets better when the people who run schools tell us what's broken, and when districts share what they build. Every district gets every fix.

You don't need to write code to help.

## Ways to help without code

- **Report what's broken.** [Open a bug report](../../issues/new?template=bug_report.yml) in plain English.
- **Ask for a better way.** [Suggest an enhancement](../../issues/new?template=enhancement.yml): the job you're trying to get done and how you do it today.
- **Share how your district works.** [Tell a district story](../../issues/new?template=district_story.yml). No name or district is required.
- **Join a discussion.** Answer a question or ask your own in [Q&A](../../discussions/categories/q-a), or share an idea in [Ideas](../../discussions/categories/ideas).
- **Review a stack as its user.** If you run work orders, rentals, purchasing or bonds, try that stack in the demo district at demo.k12stack.org and tell us where it doesn't match the work.

**Never include real student, staff or district names or records** in an issue, discussion, screenshot or pull request. Use the demo district. Security problems go to [SECURITY.md](SECURITY.md), never a public issue.

## Running it locally

- `docs/deploy.md` explains GitHub, Supabase and Vercel.
- `scripts/load-demo.sh` loads the synthetic demo district. It is never run against a real district.
- `npm run test:js` and `core/tests/run.sh` run the tests. CI also runs the secret scan (`scripts/check-secrets.sh`) and the screen tests.

## How a stack is built

Read `CLAUDE.md` (the project brief) first, then `stacks/README.md` ("Adding a stack") and `docs/stack-map.md`. `stacks/manifest.js` is the one description of every stack.

## Rules every change follows

1. One Core. A stack never keeps its own copy of a person, vendor, part, contract or student.
2. Stacks talk only through events (`stack.thing.happened`).
3. Every write passes the server's authority check. No one approves their own work.
4. Rules, laws and district policy are data with a citation, not code.
5. The web app and the iPhone app stay in sync: a change to one names the matching change to the other.
6. Every call that leaves the system goes through the outbound gate, which replaces personal details before text reaches an outside AI service (`docs/security.md` says what it catches and what it still misses). Each district brings its own AI key.
7. Synthetic data only outside a district's own server.
8. Plain-language screens: short sentences, sentence case, and the law or policy behind each rule.

## Pull requests

- Keep each pull request small and focused, with tests for what it changes.
- Describe what a district user would see before and after.
- Maintainers group accepted changes into fewer, larger merges, so yours may land together with others.
- Nothing reaches the live demo until a maintainer merges it and the release branch moves.

## Sign your work (Developer Certificate of Origin)

K12 Stack is licensed under the GNU Affero General Public License v3.0 (`LICENSE`). Contributions come in under the same license they go out under. To show you have the right to contribute your change under that license, every commit must carry a sign-off line certifying the [Developer Certificate of Origin 1.1](https://developercertificate.org/):

```
Signed-off-by: Your Name <you@example.com>
```

`git commit -s` adds it for you. Use a name and email you are comfortable having in the public history. Pull requests whose commits are missing the sign-off can't be merged.

## Code of conduct

Everyone here follows our [code of conduct](CODE_OF_CONDUCT.md).
