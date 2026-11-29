# 04. AV ("as long as administratively valuable")

## What AV means
Schedule SD's introduction says AV "affords local governments the maximum amount of discretion in determining a specific retention period for the record described." (13 TAC §7.131; VERIFIED.) It is a decision the district must make. **It is not permission to destroy now**, and K12 Stack never treats it as a fixed number.

## District options (`records.av_interpretations`)
| Interpretation | What it does |
|---|---|
| District-defined fixed period | For example 1 year after creation |
| Department-defined period within district limits | The district sets a range; the department picks within it |
| Event-based disposition | Eligible after a named event (project closed, student withdrew) |
| Retain until administrative purpose is completed | A person confirms each time |
| Retain until replaced or superseded | Eligible when a newer version exists |
| Permanent retention | Never destroyed |
| Legal review required before disposition | Counsel signs each disposition |

## Required documentation
For each AV series the district records: the interpretation, the responsible authority, the rationale, the departments it applies to, the approval date and the next review date. All six are required.

## Behavior
- **No approved interpretation → UNCONFIGURED.** The series can be classified and displayed, but automated destruction is blocked and the series appears on the compliance dashboard.
- Missing any of the six fields counts as unconfigured.
- Only "fixed period" lets the engine compute an eligibility date. Every other option keeps a person in the loop for each disposition.
- The screen says, in plain words: "AV doesn't authorize destruction. Whatever you choose must be consistent with the schedule and with law. Holds still apply."

## Most-used AV series in a district
GR1000-26c routine correspondence, GR1000-50 transitory information, GR1000-32 staff minutes, GR1000-37 photographs and recordings, GR1075-25 surveillance video, SD3350-01b discipline other than DAEP/suspension/expulsion, SD3350-02 counseling files, SD3500-09a bus video without an incident. Template: [templates/av-interpretation.md](templates/av-interpretation.md).
