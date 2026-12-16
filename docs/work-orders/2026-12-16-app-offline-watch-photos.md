# Work order: offline mode, Spotlight, photos from Photos, "Your technician is on site", and Apple Watch

Opened 2026-12-16 at the owner's direction (continues `docs/work-orders/2026-12-16-app-native-3.md`).

His words:

> I like them all except the arrival prompt should be for the end user. Not the technician. If my technician is on
> site I should know. I don't care for the one-press start either.

So: offline mode, Spotlight search, a photo shared from Photos into a new work order, the arrival notice sent to the
person who opened the work order, and the Apple Watch app. No Action button or Control Center control.

One pull request, stacked on the native-4 pull request. Nothing merges, reaches a database or goes to TestFlight
without the owner's word.

## 1. Offline mode

The app keeps a copy of the person's work orders and to-do list on the phone (readable only while the phone is
unlocked, left out of backups). Without a signal it shows that copy and keeps work order changes and new work orders
(up to 100) to send when the signal returns, oldest first. The server still decides each one when it arrives; a change
it refuses is shown, never retried. Approvals never wait offline. Signing out deletes the copy and anything waiting.

## 2. Spotlight

Work orders assigned to the person and the district's campuses are searchable from the Home Screen. The index stays
on the phone, is readable only while it is unlocked, and is emptied at sign-out.

## 3. Photos on a work order, and a photo shared from Photos

- Migration 0234: a private storage bucket `work-order-photos` and a `work_order_photos` table. The requester, the
  assigned technician or a Facilities manager may add a photo to an open work order (`add_work_order_photo`); anyone
  who may see the work order may see its photos. Paths are handed out by the server (`work_order_photo_path`), checked
  again when the photo is recorded, and written only under the district's own folder. At most 12 photos per work order.
- On the phone, every photo is redrawn smaller before it leaves (JPEG, 2048 points at most), which drops where and
  with what it was taken.
- K12 Stack in the Share sheet: a photo chosen in Photos is redrawn, kept in the app group for the app to pick up, and
  opens a new work order with the photo. The Share extension holds no sign-in and sends nothing itself.
- The app asks people not to photograph students, faces or names.

## 4. "Your technician is on site"

The notice goes to the person who opened the work order, not the technician.

- The technician turns it on in Settings > Arrival notices, after reading exactly what is sent. Off until then.
- The phone watches a 150 meter circle around the campus of each open work order assigned to the technician (20 at
  most), using iOS region monitoring. When it enters one, it sends only the work order number
  (`work_order_arrived`). No place, time on site or departure ever leaves the phone.
- Migration 0235: the server sends one in-app notice a day per work order, only when the technician turned it on,
  the work order is assigned to them and is not completed or on hold, it has a campus, it is Monday to Friday 6 AM to
  6 PM in the district's time zone, and the requester is an active person other than the technician. Topic
  `facilities.technician_arrived` ("Your technician is on site"); a push, once the district's push keys exist, carries
  the stack's name and that label only. Each notice and each switch is audited; nothing about where anyone is kept.
- Signing out stops watching.

## 5. Apple Watch

The watch app holds no sign-in, saves nothing and reaches no server. It asks the iPhone over WatchConnectivity, and
the iPhone answers as the signed-in person through the same server checks.

- Urgent work orders assigned to the person (Emergency or High priority, or late or close to it): a tap starts one;
  a spoken note (the watch's own dictation) closes one, with the same "say what you did" rule as the phone.
- Quick approvals, off until the person turns on Approve from Apple Watch in the iPhone's Settings. Only what the
  phone could approve from a notification is listed, and Approve reads the to-do and the stack's checks fresh and
  approves only when every check passes, exactly as a notification's Approve does. Anything else waits for the iPhone.
  Signing out turns it off.
- The watch must be unlocked to open the app.

## The owner's steps before TestFlight (Apple Developer > Identifiers)

1. Register the App ID `org.k12stack.app.share` with App Groups on (group `group.org.k12stack.app`).
2. Register the App ID `org.k12stack.app.watchkitapp`.
3. Then the signed build is switched to `project-widgets.yml` (see that file), together with the widget's steps.

## Not checked without a phone

The app builds and its tests pass in CI, but none of this has been run on an iPhone or an Apple Watch: offline
sending, Spotlight results, the Share sheet, arrivals at a real campus, and the watch talking to the phone.
