# 07. Public information and disclosure

Version 1.3.0 · Last verified 2026-12-07 · Source: [Gov't Code Chapter 552](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm) (Tier 1) unless noted

## Texas Public Information Act: what is covered
| Requirement | Authority | Status |
|---|---|---|
| Public information is information written, produced, collected, assembled or maintained under law or in connection with official business by a governmental body, for a governmental body that owns it, has a right of access to it or pays for it, or by an officer or employee in an official capacity. | §552.002(a) | VERIFIED |
| Information is "in connection with the transaction of official business" if created, transmitted, received or maintained by an officer or employee in an official capacity, or by someone performing official business for the governmental body, and it pertains to official business. | §552.002(a-1) | VERIFIED |
| Includes any electronic communication on **any device** if about official business. | §552.002(a-2) | VERIFIED |
| Current and former employees must forward public information from privately owned devices to the district, or preserve it in original form. | §552.004(b) | VERIFIED |
| Employees have no personal or property right to public information they created or received officially. | §552.233(a) | VERIFIED |

## Procedures and dates (read 2026-12-07)
Subchapters D to K of chapter 552 and section 552.0031 were read in full at the Legislature's site on 2026-12-07, with Gov't Code §662.003 for the holidays. The site said it was current through the 89th Legislature, 2nd Called Session, 2025. Each row states only what the subsection says. "Section last changed" is the effective date of the last amendment the section's history shows; the wording before that date was not read, so K12 Stack counts nothing for a request received earlier.

These rows are rules of the legal baseline `TX-2026.12.0` (`R-TX-PIA-004` and `R-TX-PIA-101` to `-146`; source `docs/knowledge-base/legal-governance/data/pia_procedures.py`; migration 0176). The Public Information Stack counts from them through the `pir_rules` view. This table is generated from the baseline. To change a row, change the source file and publish a new baseline version; do not edit a row here.

**Legal requirement or product practice.** The Requirement column is the legal requirement. Text in italics beginning "K12 Stack:" is what the product does about it, which is a practice, not law.

### The business-day calendar
| Requirement | Authority | Section last changed | Counted by K12 Stack | Status |
|---|---|---|---|---|
| In chapter 552 a business day is a day other than a Saturday or Sunday, a national holiday under section 662.003(a), or a state holiday under section 662.003(b). Working from another site does not change whether a day is a business day. *K12 Stack: The section took effect September 1, 2023. K12 Stack counts no business days for a request received before then: the chapter did not define the term and the practice before was not read.* | [§552.0031(a)–(b)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.0031) | 2023-09-01 | No | VERIFIED |
| An optional holiday (the days on which Rosh Hashanah, Yom Kippur or Good Friday falls) is not a business day of the district if its officer for public information observes it. *K12 Stack: The dates are not in the statute. The district enters each day its officer observes.* | [§552.0031(c); §662.003(c)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.0031) | 2023-09-01 | No | VERIFIED |
| When a national or state holiday falls on a Saturday or Sunday, the Friday before or the Monday after is not a business day if the district observes the holiday on that day. *K12 Stack: Only if the district observes it. The district enters the day; K12 Stack checks that it is the Friday before or the Monday after such a holiday.* | [§552.0031(e)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.0031) | 2023-09-01 | No | VERIFIED |
| A governmental body may designate a day on which its administrative offices are closed or operating with minimum staffing as a nonbusiness day. For an independent school district the board of trustees must make the designation. Not more than 10 days may be designated each calendar year. *K12 Stack: K12 Stack asks for the board action behind each day and refuses an eleventh in a calendar year. A school break is not a nonbusiness day unless the board designates its days.* | [§552.0031(f)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.0031) | 2023-09-01 | No | VERIFIED |
| Nine national holidays and eight state holidays, each named by date or by weekday in the section. *K12 Stack: The list holds each holiday as the section gives it. A holiday that falls on a weekend moves no other day unless the district observes it (section 552.0031(e)).* | [§662.003(a)–(b)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003) | 1999-09-01 | No | VERIFIED |

### When a request is received
| Requirement | Authority | Section last changed | Counted by K12 Stack | Status |
|---|---|---|---|---|
| A written request is made only by United States mail, electronic mail, hand delivery, or another appropriate method the district has approved, such as fax or its website, and has said so on its sign or website. A district may designate one mailing address and one email address for requests; if it posts them, it need not respond to a request received elsewhere, except by hand delivery or an approved method. *K12 Stack: Whether a given message was a written request under this section is the district's call, not the software's.* | [§552.234(a)–(d)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.234) | 2025-06-20 | No | VERIFIED |
| For subchapter G, if the district receives a written request by United States mail and cannot adequately establish the actual date it received it, the request is considered received on the third business day after the date of the postmark on a properly addressed request. *K12 Stack: It applies only when the actual date cannot be established, and only to subchapter G. K12 Stack offers the date; the person entering the request decides whether it applies.* | [§552.301(a-1)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.301) | 2025-09-01 | 3 business days | VERIFIED |
| For subchapters F and G, when the officer for public information requires a deposit or bond under section 552.263, the request for a copy is considered received on the date the district receives the deposit or bond. A request the requestor modifies in response is a separate request, received on the date the district receives the written modified request. *K12 Stack: K12 Stack counts the district's periods from the day the deposit is recorded as received, and says so on the request. Whether the deposit was required "in accordance with this section" is for the district to confirm.* | [§552.263(e), (e-1)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.263) | 2011-09-01 | No | VERIFIED |
| A governmental body significantly impacted by a catastrophe may suspend the chapter for up to seven consecutive days by notice to the Attorney General on the prescribed form, and extend once for up to seven more. A request received during the suspension is considered received on the first business day after it ends; requirements for earlier requests are tolled until then. Remote work with electronic access to records is not a catastrophe. *K12 Stack: Not counted. If the district suspends, pause and confirm every open date by hand.* | [§552.2325](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.2325) | 2021-09-01 | No | VERIFIED |
| A temporary custodian returns public information to the district not later than the 10th day after the officer for public information asks. For subchapter G, the district is considered to receive the request for that information on the date it is returned. *K12 Stack: Not counted. It changes the receipt date for some of the information in a request and not the rest.* | [§552.233(b), (d)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.233) | 2019-09-01 | No | VERIFIED |

### Dates
| Requirement | Authority | Section last changed | Counted by K12 Stack | Status |
|---|---|---|---|---|
| If the officer cannot produce the information within 10 business days after the date it is requested, the officer certifies that fact in writing to the requestor and sets a date and hour within a reasonable time when it will be available. *K12 Stack: K12 Stack counts from the day after the request was received.* | [§552.221(d)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.221) | 2025-09-01 | 10 business days | VERIFIED |
| If the district determines it has no information responsive to a request, the officer notifies the requestor in writing not later than the 10th business day after the date the request is received. | [§552.221(f)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.221) | 2025-09-01 | 10 business days | VERIFIED |
| If the requested information is subject to a previous determination that permits or requires withholding, the officer, not later than the 10th business day after the date the request is received, notifies the requestor in writing that it is being withheld and identifies the specific previous determination relied on. *K12 Stack: Whether a previous determination covers the information is a legal judgment.* | [§552.221(g)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.221) | 2025-09-01 | 10 business days | VERIFIED |
| A district that wishes to withhold information it considers within an exception, where there is no previous determination, must ask the Attorney General for a decision and state the specific exceptions that apply within a reasonable time but not later than the 10th business day after the date of receiving the written request. *K12 Stack: Which exceptions apply is a legal judgment. K12 Stack records that the request was sent and when.* | [§552.301(a)–(b)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.301) | 2025-09-01 | 10 business days | VERIFIED |
| A district that asks for a decision gives the requestor, within a reasonable time but not later than the 10th business day after receiving the request, a written statement that it wishes to withhold the information and has asked the Attorney General, and a copy of its communication to the Attorney General, redacted if that communication discloses the information. | [§552.301(d)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.301) | 2025-09-01 | 10 business days | VERIFIED |
| Not later than the 15th business day after receiving the request, the district submits written comments stating why the exceptions apply, a copy of the request, a signed statement of the date it was received or evidence of that date, and a copy of the specific information or representative samples, labelled to show which exceptions apply to which parts. | [§552.301(e)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.301) | 2025-09-01 | 15 business days | VERIFIED |
| A district that submits written comments sends a copy to the requestor not later than the 15th business day after receiving the request, redacted if the comments disclose or contain the substance of the information. | [§552.301(e-1)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.301) | 2025-09-01 | 15 business days | VERIFIED |
| If release of a person's proprietary information may be subject to an exception named in the subsection, the district that asks for a decision makes a good faith attempt to notify that person in writing, within a reasonable time not later than the 10th business day after the district receives the request, with a copy of the request and the Attorney General's prescribed statement that the person may submit reasons not later than the 10th business day after receiving the notice. *K12 Stack: Shown only when a person records that a third party is involved.* | [§552.305(d)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.305) | 2020-01-01 | 10 business days | VERIFIED |
| When information is subject to a special right of access under section 552.023 and no decision is requested, the district releases it to that person not later than the 10th business day after receiving the request. *K12 Stack: Not counted. Section 552.023 was not read.* | [§552.307(b)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.307) | 2007-06-15 | No | VERIFIED |
| If the Attorney General gives written notice that more information is needed, the district submits it not later than the seventh calendar day after the date the notice is received. If it does not, the information is presumed public and must be released unless there is a compelling reason to withhold it. | [§552.303(c)–(e)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.303) | 1999-09-01 | 7 calendar days | VERIFIED |
| The Attorney General renders the decision not later than the 45th business day after the date the Attorney General received the request for a decision, and may extend that by 10 business days by informing the district and the requestor, with the reason, during the original period. *K12 Stack: The Attorney General's date, not the district's. K12 Stack counts from the day the district recorded sending its request, which may be earlier than the day it was received.* | [§552.306(a)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.306) | 2023-09-01 | 45 business days | VERIFIED |
| As soon as practicable but within a reasonable period after the Attorney General issues an opinion, the district gives any required cost estimate, produces the information, notifies the requestor in writing that it is withholding as the opinion authorizes, or notifies the requestor that it has filed suit. Voluminous information may be produced on a certified schedule, each date not later than the 15th business day after its notice. The district is presumed to have complied if it takes one of those actions not later than the 30th day after the date the opinion is issued. *K12 Stack: The 30th day is a presumption of compliance, not a grace period.* | [§552.306(c)–(d)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.306) | 2023-09-01 | 30 calendar days | VERIFIED |
| A district that sues to withhold must bring the suit not later than the 30th calendar day after the date it receives the Attorney General's decision that the information must be disclosed. If it does not, it complies with the decision. *K12 Stack: Whether to sue is the Board's and counsel's decision. Section 552.353(b)(3) sets an earlier day, the 10th calendar day, for a suit that preserves the officer's affirmative defense.* | [§552.324(b)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.324) | 2009-09-01 | 30 calendar days | VERIFIED |
| It is an affirmative defense to prosecution for failing to give access that, not later than the 10th calendar day after receiving the Attorney General's decision that the information is public, the officer or the district filed for a declaratory judgment against the Attorney General in Travis County, and the cause is pending. | [§552.353(b)(3)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.353) | 2009-09-01 | 10 calendar days | VERIFIED |
| If by the 61st day after the date the district sends a written request to clarify or to discuss narrowing it has received no written response, the request is considered withdrawn. The district's request must state the consequences of not responding. If the requestor gave a physical or mailing address, the request is not considered withdrawn unless the district sent its request to that address by certified mail; if the request for information came by email, the district may send its request by email to the same address or another the requestor provided. *K12 Stack: K12 Stack shows the date and whether each condition was recorded. A person records the withdrawal.* | [§552.222(d)–(g)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.222) | 2015-09-01 | 61 calendar days | VERIFIED |
| The request is considered withdrawn if the requestor does not respond in writing within 10 business days after the date the statement is sent, by accepting the charges, modifying the request, or saying a complaint of overcharge was sent to the Attorney General. A statement is sent when delivered in person, deposited in the mail, or transmitted by email or fax if the requestor agreed to receive it that way. These deadlines do not affect a deadline on the district under subchapter G. | [§552.2615(b), (e)–(g)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.2615) | 2005-09-01 | 10 business days | VERIFIED |
| A requestor who fails to make a required deposit or post a required bond before the 10th business day after the date it is required is considered to have withdrawn the request for the copy. *K12 Stack: The subsection says "before the 10th business day", where others say "not later than". K12 Stack shows the 10th business day and the word "before". Whether a deposit made on the 10th day is in time is for counsel.* | [§552.263(f)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.263) | 2011-09-01 | 10 business days | VERIFIED |
| A request is considered withdrawn if the requestor fails to inspect or duplicate the information in the district's offices on or before the 60th day after it is made available, or fails to pay postage and other charges on or before the 60th day after being informed of them. | [§552.221(e)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.221) | 2025-09-01 | 60 calendar days | VERIFIED |
| A requestor completes an examination not later than the 10th business day after the information is made available, and may have two further periods of 10 business days on written request made within the period. *K12 Stack: Not counted.* | [§552.225](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.225) | 2005-09-01 | No | VERIFIED |
| If responding will require programming or manipulation of data, and compliance is not feasible or would substantially interfere with operations, or the information could be provided in the requested form only at a cost covering that work, the district gives the requestor a written statement: that the information is not available in the requested form, the form it is available in, any contract or services required, the estimated cost, and the anticipated time. The statement is due within 20 days after the district receives the request, with 10 more days if the district gives written notice within the 20 that it needs them. *K12 Stack: The subsection says "days", not business days. K12 Stack counts calendar days. Whether a request needs programming or manipulation is the district's determination.* | [§552.231(a)–(c)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.231) | 2005-09-01 | 20 calendar days | VERIFIED |
| After the statement, the district has no further obligation unless within 30 days the requestor states in writing that the requestor wants the information on the stated terms or others agreed, or in the form in which it is available. A requestor who does not is considered to have withdrawn the request. | [§552.231(d), (d-1)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.231) | 2005-09-01 | 30 calendar days | VERIFIED |

### What a missed date does
| Requirement | Authority | Section last changed | Counted by K12 Stack | Status |
|---|---|---|---|---|
| If the district does not request a decision as section 552.301 provides and give the requestor what subsections (d) and (e-1) require, the information is presumed to be subject to required public disclosure and must be released unless there is a compelling reason to withhold it. *K12 Stack: What counts as a compelling reason is for counsel.* | [§552.302](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.302) | 2005-09-01 | No | VERIFIED |
| A requestor may complain in writing to the Attorney General that the district failed to respond as section 552.221 requires. If the Attorney General finds it did, the officer for public information or a designee completes open records training not later than six months after the notice; the district may not charge the requestor for that request; and if it seeks to withhold, it asks for a decision not later than the fifth business day after the notice and releases the information unless there is a compelling reason. *K12 Stack: Not counted. Added in 2025.* | [§552.328](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.328) | 2025-09-01 | No | VERIFIED |

### Other duties
| Requirement | Authority | Section last changed | Counted by K12 Stack | Status |
|---|---|---|---|---|
| Not later than October 1 of each year, each governmental body notifies the Attorney General of the mailing address and email address it has designated for written requests. *K12 Stack: A yearly duty, not tied to a request. K12 Stack shows it here and does not track it yet.* | [§552.234(e)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.234) | 2025-06-20 | No | VERIFIED |
| The officer for public information promptly produces public information on application by any person. "Promptly" means as soon as possible under the circumstances, that is, within a reasonable time, without delay. *K12 Stack: Ten business days is not a grace period. The duty is to produce promptly; the dates below are outer limits for particular steps.* | [§552.221(a)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.221) | 2025-09-01 | No | VERIFIED |
| The officer may not make an inquiry of a requestor except to establish proper identification, to ask the requestor to clarify an unclear request, to discuss narrowing a large one, or in the two cases subsections (c) and (c-1) name (motor vehicle records and certain photographs). The district may not inquire into the purpose for which information will be used. *K12 Stack: K12 Stack has no field for a purpose.* | [§552.222(a)–(b)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.222) | 2015-09-01 | No | VERIFIED |
| Requests are treated uniformly without regard to the position or occupation of the requestor, the person on whose behalf the request is made, or whether the requestor is a member of the media. | [§552.223](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.223) | 1995-09-01 | No | VERIFIED |
| If a request will result in a charge that exceeds $40, the district gives the requestor a written itemized statement of all estimated charges, says whether a less costly way to view the records exists, and tells the requestor the responsibilities and rights the section gives, including that the request is considered automatically withdrawn without a timely written response. *K12 Stack: No charge is computed by K12 Stack. The Attorney General's cost rules were not read.* | [§552.2615(a)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.2615) | 2005-09-01 | No | VERIFIED |
| A deposit or bond for anticipated costs may be required only after the itemized statement has been given and when the estimated charge exceeds $100 for a governmental body with more than 15 full-time employees, or $50 for one with fewer than 16; or for unpaid amounts over $100 from the same requestor's earlier requests. The district must fully document the amounts first. | [§552.263(a)–(d)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.263) | 2011-09-01 | No | VERIFIED |
| A governmental body may set monthly and yearly limits on personnel time spent on one requestor's requests without recovering costs: not less than 36 hours in its fiscal year and not less than 15 hours in a month. With a limit in place it gives a written statement of time with each response, and a written cost estimate on or before the 10th day after a request that reaches the limit. The section does not apply to the news media, elected officials and publicly funded legal services organizations as it defines them. *K12 Stack: Not counted. K12 Stack does not track personnel time against a limit yet.* | [§552.275](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.275) | 2023-09-01 | No | VERIFIED |
| A school district may require a requestor who, within the preceding 180 days, accepted but failed to pay written itemized statements of estimated charges to pay the estimated charges for a new request before it is fulfilled. | [§552.2661](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.2661) | 2011-09-28 | No | VERIFIED |
| For contracting information held by an entity under a contract of at least $1 million and not maintained by the district, the district asks the entity for it in writing not later than the third business day after receiving the request. For that information the 10th and 15th business days of section 552.301 become the 13th and 18th. *K12 Stack: Not counted. If it applies, pause and confirm the dates on the request by hand.* | [§552.371](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.371) | 2020-01-01 | No | VERIFIED |
| A member of a governing board acting in the member's official capacity may inspect and duplicate public information the body maintains, promptly and without charge. Confidential information is redacted if the member asks. Attorney-client privileged information is not disclosed unless the relationship applies to the member, and the member is told it was withheld. The body may ask for a confidentiality agreement. *K12 Stack: Not a public information request. A trustee's request is handled in Board and Governance; this row is here so the office knows the difference.* | [§§552.401–552.407](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#552.403) | 2025-09-01 | No | VERIFIED |

### Not read
| Requirement | Authority | Section last changed | Counted by K12 Stack | Status |
|---|---|---|---|---|
| The text of chapter 552 that was read does not say whether asking a requestor to clarify or narrow a request stops or restarts the district's periods. *K12 Stack: K12 Stack keeps counting from the day the request was received. If counsel advises that a clarification changes the date, pause the rules concerned and track the date by hand.* | — | — | No | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Subchapters B and C of chapter 552 were not read for this stack, beyond what the records knowledge base already holds for sections 552.026 and 552.114. *K12 Stack: No exception is offered, suggested or applied by K12 Stack in this phase.* | — | — | No | UNVERIFIED — LEGAL REVIEW REQUIRED |
| The rules the Attorney General adopts under section 552.262 were not read. *K12 Stack: No charge is computed. A person enters any estimate.* | — | — | No | UNVERIFIED — LEGAL REVIEW REQUIRED |
| No court decision, open records decision or handbook was read. *K12 Stack: How a rule has been applied is for counsel.* | — | — | No | UNVERIFIED — LEGAL REVIEW REQUIRED |

### Holidays that are not business days
[Gov't Code §662.003(a)–(b)](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003), read 2026-12-07; the section's history shows it last amended in 1999. Section 552.0031(a) makes these, with Saturdays and Sundays, the days that are not business days. Columbus Day and Cesar Chavez Day are not in subsections (a) or (b).

| Class | Holiday | Authority |
|---|---|---|
| National | New Year's Day | Tex. Gov't Code §662.003(a)(1) |
| National | Martin Luther King, Jr., Day | Tex. Gov't Code §662.003(a)(2) |
| National | Presidents' Day | Tex. Gov't Code §662.003(a)(3) |
| National | Memorial Day | Tex. Gov't Code §662.003(a)(4) |
| National | Independence Day | Tex. Gov't Code §662.003(a)(5) |
| National | Labor Day | Tex. Gov't Code §662.003(a)(6) |
| National | Veterans Day | Tex. Gov't Code §662.003(a)(7) |
| National | Thanksgiving Day | Tex. Gov't Code §662.003(a)(8) |
| National | Christmas Day | Tex. Gov't Code §662.003(a)(9) |
| State | Confederate Heroes Day | Tex. Gov't Code §662.003(b)(1) |
| State | Texas Independence Day | Tex. Gov't Code §662.003(b)(2) |
| State | San Jacinto Day | Tex. Gov't Code §662.003(b)(3) |
| State | Emancipation Day in Texas | Tex. Gov't Code §662.003(b)(4) |
| State | Lyndon Baines Johnson Day | Tex. Gov't Code §662.003(b)(5) |
| State | The Friday after Thanksgiving Day | Tex. Gov't Code §662.003(b)(6) |
| State | December 24 | Tex. Gov't Code §662.003(b)(7) |
| State | December 26 | Tex. Gov't Code §662.003(b)(8) |

### The 2025 acts, as the section histories show them
| Act | Effective | Sections it touched |
|---|---|---|
| H.B. 4219 (89th Leg., ch. 452) | 2025-09-01 | Amended §552.221 and §552.301; added §552.328 |
| H.B. 4214 (89th Leg., ch. 1097) | 2025-06-20 | Amended §552.234 |
| H.B. 4310 (89th Leg., ch. 1045) | 2025-09-01 | Added subchapter K, §§552.401–552.407 |
| S.B. 765 (89th Leg., ch. 42) | 2025-09-01 | Added §552.164 (an exception; not entered as a rule) |

The bills themselves were not read. Which subsection each bill changed is UNVERIFIED — LEGAL REVIEW REQUIRED; the table records only what the codified sections' history lines say.

### Legal uncertainties, named
- **What a request to clarify does to the district's periods.** Not in the statute text read. UNVERIFIED — LEGAL REVIEW REQUIRED.
- **"Before the 10th business day" (§552.263(f)).** Other subsections say "not later than". Whether a deposit made on the 10th day is in time is for counsel.
- **Counting.** K12 Stack treats the day after receipt as the first day counted, and takes the day of receipt from the person who enters the request. A request that arrives after hours or on a nonbusiness day is the district's call.
- **"Days" in §552.231 and §552.275** are counted as calendar days because the subsections do not say business days.
- **§552.2211 refers to §552.233** as printed on the Legislature's site. Recorded as printed.
- **Counsel.** No Texas attorney has reviewed these readings. A district's counsel confirms each one in the product before the district relies on it (decision P8, `docs/decisions/0007-public-information.md`).

### Superseded statements (kept, per GOVERNANCE.md)
Replaced on 2026-12-07 by the rows above, because the sections were then read in full.

| Requirement | Authority | Status |
|---|---|---|
| The officer for public information must "promptly" produce public information: "as soon as possible under the circumstances, that is, within a reasonable time, without delay." | §552.221(a) | VERIFIED |
| To withhold information under an exception, the district must ask the Attorney General for a decision, stating the exceptions, "not later than the 10th business day" after receiving the written request (unless a previous determination applies). | §552.301(a)–(b) | VERIFIED |
| A mailed request whose receipt date can't be established is treated as received on "the third business day" after a date the subsection specifies. | §552.301(a-1) | REQUIRES REVIEW (subsection only partly read) |
| Consequences of missing the deadline. | §552.302 | REQUIRES REVIEW (heading read only) |
| What the district must send the requester after asking for an AG decision. | §552.301(d) (opening words read only) | REQUIRES REVIEW |
| Timelines for notice to third parties, cost estimates and charges. | Other sections of Chapter 552 (not identified this session) | UNVERIFIED — LEGAL REVIEW REQUIRED |

## Preservation obligations
- A record subject to a PIA request may not be destroyed until the request is resolved (LGC §202.002(b)). VERIFIED.
- Retention of request files: released or withdrawn, request fulfilled or withdrawn + 1 year (GR1000-34a); exempted, exemption notification + 2 years (GR1000-34b). VERIFIED.

## Confidential information and FERPA
| Requirement | Authority | Status |
|---|---|---|
| The PIA does not require release of education records except in conformity with FERPA (20 U.S.C. §1232g). | §552.026 | VERIFIED |
| Student records (FERPA education records, and admission applications) at state-funded educational institutions are confidential and excepted from required disclosure. | §552.114(a)–(b) | VERIFIED (opening text; remaining subsections not read) |
| FERPA disclosure rules, directory information, parental rights, and the Attorney General's practice of school districts redacting FERPA-protected information without a ruling. | 34 CFR Part 99; AG guidance | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Other common exceptions (attorney-client, personnel, law enforcement, security) | Chapter 552, Subchapter C | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Records of FERPA disclosures are retained under SD3225-02a/b; written consents under SD3225-02c. | Schedule SD | VERIFIED |

## Records searches (recommended practice)
1. Log the request with its received date and the 10th-business-day date.
2. Identify custodians, systems and series likely to hold responsive records, including personal devices (§552.002(a-2)).
3. Place a hold on everything in scope ([05](05-legal-holds.md)).
4. Search, collect and de-duplicate. Record what was searched and how.
5. Flag likely confidential content (student, personnel, security) for review.

## Redaction
- Student information is redacted under §552.114 and FERPA; other exceptions need an AG ruling unless a previous determination applies. The specific rules for what may be redacted without a ruling are UNVERIFIED and must be confirmed with counsel.
- K12 Stack redaction tools may **suggest** redactions. A person approves every redaction and every release. The released set and the redaction log are kept with the request (GR1000-34).

## Disclosure workflow in K12 Stack
K12 Stack already runs public information requests through the shared task engine (CLAUDE.md, "Tasks"). This knowledge base adds:
- the Public Information Stack (migrations 0174, 0175): each request's dates counted from the register above, on the business-day calendar of §552.0031, with every step a person records;
- the 10-business-day AG deadline as a tracked date (§552.301(b));
- an automatic hold on records tagged as responsive;
- retention of the request file under GR1000-34a or -34b depending on outcome;
- a FERPA flag on any student-linked record, with a reminder of §552.026 and §552.114.
