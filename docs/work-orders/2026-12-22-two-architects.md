# Work order: at least two System Architects, and the superintendent as backup

Opened 2026-12-22 on the owner's words: "You need at least 2 architect roles at all times and the superintendent should have
architect access as the third backup", as "an option in settings to log in as architect". Held with End access.

## Built (0354)

| What | How |
|---|---|
| Two at all times | `_architects()` counts the ones who can sign in. Ending one, turning an account off, changing its level or recording its last day is refused while it would leave fewer than two |
| Naming one | Core › Overview, on the website and the iPhone app: `name_architect`, `end_architect`. Someone on staff keeps their own record and steps in when they need to. The other System Architects are told |
| The superintendent as backup | Settings › System Architect access: `start_architect`, with a reason. An hour, on that device only. The System Architects are told, and it is in the audit log |
| What stepping in allows | What a System Architect may do, and no more: no records, no approvals. They can't give themselves a role, an office or an approval, and can't approve what they set up while stepped in |
| While it is on | A line on every website screen with the way back, and Core is the only stack that opens. On the iPhone, leaving the screen goes back |

## The cases the owner's message didn't settle, and what is built

| Case | Built |
|---|---|
| A new district with one so far | It opens with one. Core asks for the second on Overview, and its System Architect and superintendent are reminded, until there are two |
| A planned last day | Refused while it would leave fewer than two: name another first |
| A dismissal or a pause | Works at once, and ends their System Architect access too, even if one is left. The ones who remain and the superintendent are asked to name another |
| A dismissal that would leave nobody able to run the setup | The sign-up owner's System Architect account stays on, and Human Resources is told, until another is named |
| A superintendent who leaves, or is acting | The backup is whoever holds the superintendent's level that day, acting included. It ends the moment they don't |

## The four places that move together

| Place | What it needs |
|---|---|
| The app | In this pull request, website and iPhone. The rest of Core's setup is on the website only, as before |
| The demo | In this pull request: `demo_architects.sql`. The IT Director is the second System Architect. One demo reload after the merge |
| The wiki | A page, "Two System Architects", after the release |
| The website (k12stack.org) | A line where Core is described, after the release |

## Not tested
On a real phone.
