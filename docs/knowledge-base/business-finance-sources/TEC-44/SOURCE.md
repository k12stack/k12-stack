# TEC-44: Texas Education Code, Chapter 44, Fiscal Management

- **Document:** Education Code, Title 2, Subtitle I, Chapter 44, Fiscal Management, as published by the Texas
  Legislature (PDF, 37 pages). The newest amendment in the budget sections is Acts 2025, 89th Leg., R.S., Ch. 1005
  (S.B. 1453), Sec. 1, eff. January 1, 2026, to § 44.004. The PDF was generated on 2026-04-09.
- **Supplied by:** the owner, 2026-12-02 ("Here are the rules").
- **The PDF is not in this repository.** What is here is its size and SHA-256, so anyone can get the same text from
  `statutes.capitol.texas.gov` and confirm it is the one that was read.

| File | Bytes | SHA-256 |
|---|---|---|
| `ED.44.pdf` | 216,472 | `4fe6fd238a5287d0e17393473da9a0245da19a23e317afdd191e8aa386e13091` |

It covers source V-03 (the statute half; the FASRG budget section is still not supplied), the statute half of V-04,
and the Chapter 44 half of V-09 (subchapter B, purchasing), which has **not been read yet**.

## What has been read, and where it is

Read 2026-12-02. Each row is a legal requirement in the statute, not a recommended practice.

| Requirement | Where | Used by |
|---|---|---|
| A district's fiscal year begins July 1 or September 1, as its board decides. | § 44.0011 | context only |
| The superintendent prepares, or has prepared, a proposed budget of all estimated revenue and proposed expenditures for the next fiscal year, on or before a date the State Board of Education sets. It follows generally accepted accounting principles, SBOE rules and the board's adopted policies. | § 44.002(a), (b) | BF-18 step 1 |
| When the budget is prepared, the board president calls a board meeting to adopt it. | § 44.004(a) | BF-18 step 4 |
| Notice of the budget and proposed tax rate meeting is published in a daily, weekly or biweekly newspaper published in the district (or, if there is none, one of general circulation in the county of the central office), **not earlier than the 30th day or later than the 10th day before the hearing**. | § 44.004(b) | BF-18 step 2; the only date the system checks |
| The notice's size, headline type, content and comparisons; the Comptroller prescribes its language and format, and a notice that does not substantially conform to that format is not valid. | § 44.004(c), (c-1), (c-2), (d) | not built: the system does not draft the notice (see below) |
| A property owner may enjoin tax collection when (b), (c), (c-1), (c-2), (d) or (i) were not met and the failure was not in good faith. | § 44.004(e) | the reason step 2 blocks adoption |
| At that meeting the board adopts a budget covering all expenditures for the next fiscal year. Any taxpayer may attend and take part. | § 44.004(f) | BF-18 step 5 |
| The budget is adopted before the tax rate for the tax year in which the fiscal year begins, unless the district elects under Tax Code § 26.05(g) to adopt the rate first; then it publishes notice and holds another public meeting after the rate is adopted, before adopting the budget. | § 44.004(g), (j) | BF-18 step 5 |
| A July 1 district may use the certified estimate of taxable value for the notice if the certified roll has not arrived by June 7; the rest of (h) and (i) is about adopting the tax rate. | § 44.004(h), (i) | not built: tax rates are not in this stack |
| With the notice, the district posts a summary of the proposed budget on its website (or in its central office if it has no website): per-student and total spending on instruction, instructional support, central administration, district operations, debt service and any category the commissioner names, compared with last year's actual spending. | § 44.0041 | BF-18 step 3 |
| The adopted budget is filed with TEA on or before a date the SBOE sets, by SBOE rules. | § 44.005 | BF-18 step 7 |
| On final approval, the district posts the adopted budget on its website, prominently linked, and keeps it there until the third anniversary of its adoption. | § 44.0051 | BF-18 step 6; the "keep posted until" date |
| Public funds may not be spent except as the adopted budget provides. The board may amend the budget or adopt a supplementary emergency budget for necessary unforeseen expenses. Amendments are prepared and filed by SBOE rules. | § 44.006 | BF-18 locks the adopted version; BF-19 |
| Purchases of goods and services (other than produce or vehicle fuel) valued at $100,000 or more in the aggregate for each 12-month period are made by the best-value method among competitive bidding, competitive sealed proposals, a request for proposals, an interlocal contract, a Gov't Code ch. 2269 method for construction, a reverse auction, or a political subdivision corporation. | § 44.031(a) (as amended by S.B. 1173, eff. Sept. 1, 2025) | 0085 threshold (already in use); BF-13 |
| In deciding the award the district considers price, the vendor's reputation and quality, how well the goods or services meet its needs, past relationship, the effect on HUB rules, total long-term cost, for most purchases whether the vendor is based in or employs 500 people in Texas, and any other factor listed in the request. | § 44.031(b) | BF-13: shown beside the scores |
| The board may adopt rules and procedures for acquiring goods or services. | § 44.031(d) | why the method is the district's own words |
| Notice of the time and place bids, proposals or qualifications responses are received and opened is published in the county of the central office once a week for at least two weeks before the deadline. | § 44.031(g) | BF-13: a note on the timeline, not a gate |
| An item available from only one source (patent, copyright, secret process or monopoly; a film, manuscript or book; a utility; a captive replacement part) may be bought without a § 44.031(a) method. | § 44.031(j), (k) | context only (the sole-source vendor exemption already exists) |
| A district may approve change orders when plans change or quantities go up or down, and may give an administrative official general authority to approve them. The total price goes up only if money for it is approved from available money (or time warrants). A contract of $1 million or more cannot be raised by more than 25 percent. | § 44.0411(a)–(d) (the second sentence of (d), on a contract that crosses $1 million by change order, is garbled in the supplied PDF; `co_cap_problem` applies it to construction contracts, 0010) | BF-14 change orders, construction change orders |
| Approving or voting for spending beyond the adopted, amended or supplementary budget, or failing in a duty to prepare or follow the budget, is a Class C misdemeanor. | § 44.052 | context only |

## Not in this file, so UNVERIFIED — LEGAL REVIEW REQUIRED

- **The SBOE dates** for preparing (§ 44.002) and filing (§ 44.005) the budget, and the SBOE rules for filing and
  amending it. They are in the Administrative Code and the FASRG budgeting module, which have not been supplied. The
  system computes no deadline from them.
- **The Comptroller's prescribed notice form** (§ 44.004(d)). The system records that the notice ran and when; it does
  not draft or check the notice's content.
- **What "concurrently" means** in § 44.0041 (same day as the notice, or within the same window). The system asks for
  the date the summary was posted and flags it when it differs from the notice date, but does not block on it.
- **Whether a cross-function transfer needs a board amendment.** § 44.006 says the board may amend; it does not say
  which changes are amendments. That is in SBOE rules and the district's CE(LOCAL) (BF-19).
- **Subchapter B beyond § 44.031 (a), (b), (d), (g), (j), (k)** is in this file and not read yet: § 44.0311 onward
  (delegation, electronic bids, § 44.0352 and the rest). What a cooperative purchase must document is not in what
  was read, so BF-14 makes it a district setting.
- **2 C.F.R. part 200** (V-12): the federal micro-purchase and simplified acquisition figures. Not supplied; the
  district enters them, and its own figures apply only behind their gates (BF-13).
