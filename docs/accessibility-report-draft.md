# Accessibility conformance report: DRAFT

**DRAFT. Do not send this to anyone.** No person has tested K12 Stack with a keyboard, VoiceOver or NVDA yet. Until someone has, using the
test script at the end, this report may not be given to a district, a buyer or the public, and nobody may say that K12 Stack conforms.

The shape follows the Voluntary Product Accessibility Template (VPAT) 2.5 for WCAG. VPAT is a mark of the Information Technology Industry
Council; this is not their form, only the same questions in the same order.

| | |
|---|---|
| Product | K12 Stack, the website (`app/`) and the iPhone app (`ios/`) |
| Version | The branch this file is on, not released |
| Report date | December 24, 2026 |
| Standard | WCAG 2.1, levels A and AA |
| Written by | An automated builder, from the sources named below. No person has checked it |
| Contact | To be filled in by the owner |

## What was tested, by what, and when

Two things only. Everything else says **Not tested**.

1. **The automatic check** (`app/tests/a11y.mjs`). It reads each screen of the website as a browser drew it, in light and in dark, on every screen and
   every form that `app/tests/smoke.mjs` opens, with made-up data. The project's rule is that a merge stops when it finds something. **It has not run on the
   screens this branch adds or changes**, because this branch was written on a machine with no browser. Before this report is used, copy the last clean
   run here. Date: ____________ Run number: ____________
2. **Reading the source**, December 24, 2026: `app/tests/design.test.mjs` (every field has a name) and the parts of the code named in the remarks.

The automatic check can find a missing name. It can't tell whether a name makes sense, whether the order is right, or whether anyone can finish a task.
Automatic checks find only part of the problems a page can have.

## Terms

| Term | What it means here |
|---|---|
| Checked by machine | The automatic check looks for this on every screen it opens, and a merge stops when it finds something. It is not a claim of conformance, and it stands only once the last clean run is filled in above |
| Partly supported | Some of it was seen in the source; the remark says what is missing |
| Not supported | It was looked for and is not there |
| Not applicable | The product has nothing this is about |
| Not tested | No person and no tool has tested it |

No line in this report says "Supports". That word waits for a person's test.

## Table 1: Level A, the website

| Criterion | Level | Remarks |
|---|---|---|
| 1.1.1 Non-text content | Partly supported | Checked by machine for pictures, drawings and buttons that belong to K12 Stack. A picture a teacher adds has words only when the teacher writes them; the teacher is told when they are missing (0596). Files a district loads are only as readable as they were made |
| 1.2.1 Audio only and video only | Partly supported | A teacher's voice comment has one line of words, not all of them. A recording or video a teacher adds has words only when the teacher writes them |
| 1.2.2 Captions (recorded) | Not supported | K12 Stack doesn't add captions. The teacher is asked for the words; a video's own captions show if it has them. Board recordings can carry captions the district loads |
| 1.2.3 Audio description or media alternative | Not supported | None is made or asked for |
| 1.3.1 Info and relationships | Partly supported | Checked by machine for headings, table headers and labels. Not tested by a person |
| 1.3.2 Meaningful sequence | Not tested | |
| 1.3.3 Sensory characteristics | Not tested | |
| 1.4.1 Use of color | Not tested | States carry words beside their color in the source. Nobody has looked at every screen |
| 1.4.2 Audio control | Not tested | Read aloud starts only when pressed, with Stop and Pause beside it |
| 2.1.1 Keyboard | Partly supported | Checked by machine for things that work by a click only and for areas that scroll. The network map is a picture; its devices are listed on another tab. Drawing on a student's page and placing a comment on a spot need a pointer. Not tested by a person |
| 2.1.2 No keyboard trap | Not tested | |
| 2.1.4 Character key shortcuts | Not tested | None was found in the source of the class screens |
| 2.2.1 Timing adjustable | Not tested | A timed quiz has a limit its teacher sets and can lengthen for a student. A staff sign-in ends after a time the district sets |
| 2.2.2 Pause, stop, hide | Not tested | |
| 2.3.1 Three flashes | Not tested | |
| 2.4.1 Bypass blocks | Partly supported | The first Tab on a staff screen offers "Skip to the screen", seen in the source. The family and student pages have "Skip to the page". Not tested by a person |
| 2.4.2 Page titled | Checked by machine | |
| 2.4.3 Focus order | Partly supported | Checked by machine for orders set by hand. Not tested by a person |
| 2.4.4 Link purpose | Not tested | A teacher is told when a link in a class says only "here" |
| 2.5.1 Pointer gestures | Not tested | |
| 2.5.2 Pointer cancellation | Not tested | |
| 2.5.3 Label in name | Not tested | |
| 2.5.4 Motion actuation | Not applicable | Nothing on the website is worked by moving the device |
| 3.1.1 Language of page | Checked by machine | The page's language is set, and changes to Spanish when a person picks Spanish |
| 3.2.1 On focus | Not tested | |
| 3.2.2 On input | Not tested | Some lists open another screen as soon as a choice is made |
| 3.3.1 Error identification | Not tested | |
| 3.3.2 Labels or instructions | Checked by machine | Every field has a name. Whether the names help was not tested |
| 4.1.1 Parsing | Partly supported | Checked by machine for ids used twice where a label points at them |
| 4.1.2 Name, role, value | Partly supported | Checked by machine for names. Roles and states were not tested |

## Table 2: Level AA, the website

| Criterion | Level | Remarks |
|---|---|---|
| 1.2.4 Captions (live) | Not applicable | K12 Stack shows no live video |
| 1.2.5 Audio description | Not supported | None is made or asked for |
| 1.3.4 Orientation | Not tested | |
| 1.3.5 Identify input purpose | Not tested | Some sign-in fields say what they are for; most forms were not looked at |
| 1.4.3 Contrast (minimum) | Checked by machine | In light and in dark. Text over a picture is not measured |
| 1.4.4 Resize text | Not tested | |
| 1.4.5 Images of text | Not tested | A PDF a teacher adds may be a picture of a page; the teacher is told |
| 1.4.10 Reflow | Not tested | The check opens some screens at 390 pixels wide, and does not look for this |
| 1.4.11 Non-text contrast | Not tested | |
| 1.4.12 Text spacing | Not tested | |
| 1.4.13 Content on hover or focus | Not tested | |
| 2.4.5 Multiple ways | Not tested | |
| 2.4.6 Headings and labels | Not tested | |
| 2.4.7 Focus visible | Not tested | |
| 3.1.2 Language of parts | Not supported | Words a teacher writes in another language aren't marked as such |
| 3.2.3 Consistent navigation | Not tested | |
| 3.2.4 Consistent identification | Not tested | |
| 3.3.3 Error suggestion | Not tested | |
| 3.3.4 Error prevention (legal, financial, data) | Not tested | |
| 4.1.3 Status messages | Not tested | Messages at the foot of the screen are marked as a status in the source |

## Table 3: the iPhone app

Every criterion, A and AA: **Not tested.** No automatic check reads the app's screens. From the source: buttons that are only a picture have a spoken
name where one was added, text uses the phone's own sizes, and the app follows Reduce Motion and Reduce Transparency. None of that has been tried with VoiceOver.

## Known problems

- Captions and audio description are not made by K12 Stack.
- Drawing on a page, and placing a comment on a spot, can't be done from a keyboard. A comment on the whole piece can.
- The network map is one picture to a screen reader.
- Spanish has not been read by a person who speaks it natively.

## Test script for a person

About two hours. Use the demo district, never a real one. Write down what you used (browser, version, screen reader, version) and the date.
For each step write: worked, worked with trouble (what), or could not be done.

**With a keyboard only, on the website.** Put the mouse away.
1. Open the demo and choose the teacher. Can you always see where you are?
2. Press Tab once, then Enter on "Skip to the screen". Open Course pages from the menu.
3. Open "Add to the page", write a page with a heading, add a file, read the advice, save it, and close it. Does the keyboard come back to where you were?
4. Open Grade work, open one student, choose a level on the rubric, and save.
5. Change user to the student. Open a piece of work, write two lines, turn it in, and take it back.
6. Start the quiz. Answer one of each kind, move one in "Put in order" with Up and Down, and turn it in.
7. Change user to the parent. Open Grades, then Messages, and send a message.
8. Zoom the browser to 200%, then 400%. Do steps 5 and 7 again. Is anything cut off or on top of something else?

**With VoiceOver on a Mac (Safari), then NVDA on Windows (Firefox or Chrome).** Look away from the screen.
1. Move by headings through the parent's Home and Grades. Do they tell you what is on the page?
2. Read the table of work. Do you hear which column each cell is in?
3. Open a form and leave a needed field empty. Are you told what is missing, and where?
4. Send a message. Do you hear that it was sent?
5. Open the class page with the story mountain. Do you hear the words for the picture? Press Read aloud: can you stop it?
6. Take the quiz. Do you hear how much time is left, and when an answer is saved?
7. Choose Español. Do you hear Spanish read with a Spanish voice?

**With VoiceOver on an iPhone.**
1. Swipe through the parent's Home, Grades and Messages. Is anything silent, or only "button"?
2. Open a piece of work as the student, write, and turn it in.
3. Set the largest text size. Do both again. Is anything cut off?

When it is done, change each line above to what was found, name who tested it and when, and only then take DRAFT off.

## For counsel

- Which accessibility rule, and which date, binds a Texas district and a maker of free software. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether a district must have this report before it uses K12 Stack, and who signs it. UNVERIFIED — LEGAL REVIEW REQUIRED.
