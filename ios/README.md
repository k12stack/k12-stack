# K12 Stack for iPhone and iPad

The native app. Its first job is voice: with the app closed, a person says "Hey Siri, ask K12 Stack" and what
they need, and K12 Stack's own server answers as that person.

- "Am I low on any stock" and "Is there money in this account" are answers the stacks publish (`my_answers`, `answer_step`).
- "How many work orders are in the system", "What's our mean time to resolution" and the other questions in
  `docs/work-orders/2026-12-15-more-shortcuts.md` are answers too (0228), each offered only to the people who read
  its records. "Submit a work order" asks maintenance or technology first.
- "It's cold in my room" starts the maintenance request the Work Order Stack publishes (`my_processes`, `process_step`).
  Siri reads it back and sends it only after a yes.

The design that binds this code is `docs/design/voice.md`. The work order is `docs/work-orders/2026-12-13-voice.md`.

## What is here

| Path | What it is |
|---|---|
| `Packages/K12StackCore` | Everything that needs no screen: placing a sentence, the questions, the server requests. Apple's own frameworks only (Foundation, and Compression to unpack Office files), with unit tests |
| `K12Stack/Services` | The one door to the network (`Backend`), the Keychain, and the few settings kept on the phone |
| `K12Stack/App`, `K12Stack/Views` | The app's own screen: what is waiting on you, and a place to ask |
| `Packages/K12StackCore/Sources/K12StackCore/EverydayFinder.swift`, `K12Stack/Views/EverydayHomeViews.swift` | Home for everyday staff, in the order of the website's Today, and the matches over the ask bar as a person types. It searches only the lists the server gave this person. Its words and its list of who counts as everyday staff are the website's (`app/me/places.js`, `app/tiers.js`), and a test fails when they differ |
| `Packages/K12StackCore/Sources/K12StackCore/Notices.swift`, `K12Stack/Views/MyNoticesView.swift` | My notices, from the bell on Home: the same list as the website's bell (Core 0146), each opening the phone's own screen when there is one, and how the person wants each kind |
| `K12Stack/Intents` | The Siri shortcuts. Every one requires an unlocked phone |
| `K12Stack/Services/MileageTracker.swift` | Mileage tracking, off until the person turns it on. The only code that reads the phone's location, and it never talks to the server: only a day's date, miles and description are sent, after the person approves the day (`docs/work-orders/2026-12-15-app-mileage.md`) |
| `K12Stack/Views/LocationSharingView.swift`, `K12Stack/Views/StaffMapView.swift` | Sharing location with the person's supervisors, off until they turn it on, and a supervisor's map of their own staff who share (0232). The tracker hands readings to `AppModel`, which sends one only as `LocationSharePolicy` (K12StackCore) decides: never from home, work hours only, last position only |
| `K12Stack/Services/DocumentReader.swift`, `K12Stack/Views/UploadViews.swift`, `K12Stack/Views/DocumentForms.swift` | Scan a document (0310): the camera, a photo, a PDF or a Word, Excel or PowerPoint file. The phone reads the words and covers tax ids, card and account numbers; `recognize_document` says what it looks like and what can be done with it. The file leaves the phone only when the person confirms a step, and a W-9 or a letter about bank details never does |
| `ContractReviewView` in `DocumentForms.swift` | A contract in review (0311), to read. Anyone on staff can send one in or send a corrected copy. Purchasing answers the checks and clears it on the website |
| `K12Stack/Views/SignInSecurityViews.swift`, `Packages/K12StackCore/Sources/K12StackCore/SignInSecurity.swift` | A second sign-in step (Core 0288, `docs/design/backups-and-mfa.md`): setting up an authenticator app, its code at sign-in, a spare, removing one, a code again before a sensitive step, the district's rule to read, and resets two administrators approve. The apps are added and checked through the sign-in service's own MFA API; a code that checks out replaces the stored session in the Keychain. Backups (0289): status, history and Run now. Backup keys, where copies go, approvals and downloads stay on the website |
| `Packages/K12StackCore/Sources/K12StackCore/SetupFiles.swift`, `K12Stack/Services/SetupFileReader.swift` | Any CSV, Excel, Word or PDF list turned into a sheet on the phone (0542). Only its column names and the shapes under them are sent to be matched, and only matched columns are loaded. A file with what looks like Social Security numbers stops on the phone, and in a practice district the file never leaves it |
| `K12Stack/Views/SetupViews.swift`, `SetupFileViews.swift`, `SetupListsViews.swift`, `APISettingsViews.swift`, `PracticeViews.swift` | Set up your district (0540 to 0545): the board, loading a file and taking it back, lists to send, work for another program, the API's settings, and the demo's practice district (0500). In Settings, on the demo's list of people, and under System Architect access |
| `project.yml` | The XcodeGen spec. The Xcode project is generated, never committed |

The app is only an interface, like the web App. It calls the same server functions as the signed-in person and
keeps no student, staff or money record on the phone. The functions it may call are listed in `ServerCall`, and
`app/tests/ios.test.mjs` fails if that list grows past what the web App may call.

## Building it without a Mac

Two build machines can build it. Neither needs anything installed on your own computer.

1. **GitHub Actions** (`.github/workflows/ios.yml`) runs the unit tests and an unsigned simulator build on every pull
   request that touches `ios/`. It needs no Apple account and no secret.
2. **Codemagic** (`codemagic.yaml` at the repository root) has two workflows, both started by hand:
   - `ios-compile-check`: the same tests and unsigned build.
   - `ios-testflight`: a signed build sent to TestFlight.

## The owner's steps for a build on a real iPhone

These are done in your own accounts. Nothing in this repository does them for you.

1. **Apple Developer Program.** The membership must be active.
2. **App record.** In App Store Connect, create the app with the bundle ID `org.k12stack.app` and the name K12 Stack.
3. **App Store Connect API key.** Create one and add it in Codemagic's team settings under the name
   `K12 Stack App Store Connect key`, the name `codemagic.yaml` looks for.
4. **Codemagic.** Add this repository as an app. Add a variable group named `k12stack_server` with `K12_SERVER_URL`
   (the server's own address, ending at `.supabase.co`), `K12_SERVER_KEY` (the publishable key the web App uses,
   never a secret key) and `K12_WEB_URL`. The app opens on that server with nothing to type, and its demo district
   shows on the sign-in screen. To keep a real district and a separate demo server side by side, also add
   `K12_DEMO_SERVER_URL`, `K12_DEMO_SERVER_KEY` and `K12_DEMO_WEB_URL`; the app then offers both with one tap under
   Change district. A setting reaches the phone only in the next build.
5. **Sign-in address.** In the project's sign-in settings, add `k12stack://auth-callback` to the allowed redirect
   addresses. Without it, Google and Microsoft sign-in from the phone are refused. The demo people need no change.
6. **Start the build.** Run `ios-testflight` in Codemagic, then install from TestFlight on an iPhone with iOS 27.
7. **Apple's questions.** App Store Connect asks about encryption and about data collection. The answers are yours to
   give. For reference: the app uses only the system's own HTTPS and Keychain, and it sends data only to the
   district's own K12 Stack server, and a SHA-256 check during sign-in. The owner's answer to the encryption
   question was "None of the algorithms mentioned above", so Info.plist carries `ITSAppUsesNonExemptEncryption`
   set to false and later builds skip the question. Change it only if the app adds its own encryption.

## Running it on a Mac

    brew install xcodegen
    cd ios && xcodegen generate
    open K12Stack.xcodeproj

Put your team in `Config/Signing.local.xcconfig` as `K12STACK_TEAM_ID = …`. The file is ignored by git.

## Pointing the app at a server

In this order: the district's device management (managed app configuration keys `K12ServerURL`, `K12ServerKey`,
`K12WebURL`), an address typed on the setup screen or taken from a setup link
(`k12stack://setup?url=…&key=…&web=…`, which the app shows and asks about before using), then the address the build
carries. The app refuses a secret key.

## What has and has not been tested

Read the pull request and `docs/work-orders/2026-12-13-voice.md` for the current state. Siri behaviour can only be
tested on a real iPhone.
