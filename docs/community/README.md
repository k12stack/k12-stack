# Community: how feedback becomes work

K12 Stack is built in the open. People who run school operations tell us what's broken in public, and every district gets the fix. This page is the maintainers' playbook for that loop.

## One front door

| What someone has | Where it goes |
|---|---|
| Something broken | Issue: **Bug report** form |
| A better way to do a job | Issue: **Enhancement** form |
| How their district works today | Issue: **District story** form |
| An idea, a question, a comment on a social post | Discussion |
| A security problem | Private vulnerability reporting (`SECURITY.md`), never public |
| Website feedback | An issue here with `area: website` (the website repository keeps Issues off) |

Every form asks people to leave out names and real records, and to use the demo district for screenshots.

## Discussions categories (proposed)

| Category | Format | Who posts |
|---|---|---|
| Announcements | Announcement | Maintainers only |
| Ideas | Open-ended discussion, with voting | Anyone |
| Q&A | Question and answer | Anyone |
| District stories | Open-ended discussion | Anyone |
| Show and tell | Open-ended discussion | Anyone |
| What's broken? | Open-ended discussion | Maintainers start the weekly thread; anyone answers |

## Labels

The full list, with colors, is in `.github/labels.yml`. Groups:

- **Type:** `type: bug`, `type: enhancement`, `type: story`, `type: docs`, `type: security`
- **Stack:** one per stack in `stacks/manifest.js` (for example `stack: work-orders`), plus `stack: core`, `area: app`, `area: website`
- **Status:** `needs triage`, `needs details`, `accepted`, `in work order`, `shipped`, `won't do`
- **Community:** `good first issue`, `help wanted`, `district-requested`, `texas-law`

## The loop

1. **Within two business days:** answer every new issue, discussion and social comment. When feedback arrives on social media, link the right form, or file it for the person with their words quoted and no personal details.
2. **Weekly:** label new items, merge duplicates, ask for missing details (`needs details`).
3. **Monthly community build review:** the most-voted enhancements become entries in `docs/backlog.md` or a work order in `docs/work-orders/`. The owner approves what gets built.
4. **When a fix ships:** it goes out in the next grouped merge, the issue closes with a link, and the release notes and the monthly "You said, we built" post credit the reporter by GitHub handle only.

## Repository settings (owner only)

These are settings, not files, so a maintainer with admin rights turns them on:

- **k12stack/k12-stack:** Issues on; Discussions on with the categories above; private vulnerability reporting on (Settings > Code security); the labels in `.github/labels.yml` created; the DCO app or an equivalent required check for the sign-off in `CONTRIBUTING.md`.
- **k12stack/web:** Issues off, so website feedback comes here with `area: website`; private vulnerability reporting on.
- Both: two-factor authentication required for every member of the organization.
