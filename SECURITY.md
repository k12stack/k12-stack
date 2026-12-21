# Security policy

K12 Stack is free, open-source software that school districts run themselves. Please report security problems privately so a fix can ship before the problem is public.

## How to report

- **Preferred:** GitHub private vulnerability reporting. Open the **Security** tab of this repository and choose **Report a vulnerability**.
- **Email:** security@k12stack.org <!-- OWNER: placeholder. Create this role mailbox (or change it to the address you choose) before this file goes live. Never a personal or work address. -->

Please do **not** open a public issue, discussion or pull request for a security problem.

Tell us what you found, where (file, screen or server function), how to reproduce it, and what someone could do with it. Use the demo district for any example. Never send real student, staff or district records.

## What to expect

- We acknowledge a report within 5 business days.
- We tell you whether we can reproduce it and what we plan to do.
- We credit you by GitHub handle when the fix ships, unless you ask us not to.
- There is no bug bounty.

## Scope

- **In scope:** this repository (the database migrations and server functions, the web app, the iPhone app, the collector and the gateway) and the demo at demo.k12stack.org.
- **Supported version:** `main` only, while K12 Stack is in development and pilot.
- **Out of scope:** a district's own deployment and its settings (report those to the district), denial-of-service tests, social engineering, and anything that touches real people's data.

The demo runs on synthetic data only. If you ever see what looks like a real person's record in the demo or in this repository, report it the same private way.
