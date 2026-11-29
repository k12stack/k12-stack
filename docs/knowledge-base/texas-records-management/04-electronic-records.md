# 04. Electronic records management

Version 1.0.0 · Last verified 2026-11-29

## The legal baseline
Three verified rules govern every electronic format. Everything else in this section applies them.

| Rule | Authority | Status |
|---|---|---|
| A record is a record "regardless of physical form," including electronic media and sound or video recordings. | LGC §201.003 | VERIFIED |
| Retention periods apply in any medium. Electronic records must stay accessible, with any hardware or software needed to read them, for the full period. Email, websites and electronic publications are named. Social media content may be a record and is retained by content and function. | Schedule SD introduction (13 TAC §7.131) | VERIFIED |
| Public information includes "any electronic communication created, transmitted, received, or maintained on any device" about official business. Employees who keep it on a privately owned device must forward it to the district or preserve it for the required period. | Gov't Code §§552.002(a-2), 552.004(b) | VERIFIED |

**Retention follows content, not format.** An email, Teams chat, text message or post takes the period of the series its content belongs to. A message to a parent about a student's absences is SD3275-01a (AV); a contract negotiation email is GR1000-25; general correspondence is GR1000-26a/b/c.

Below, **Legal requirement** means a VERIFIED rule above or a series in [02](02-retention-schedules.md). **Recommended practice** is K12 Stack's guidance (Tier 4) and is not law.

## Email
- **Legal requirement.** Retained by content. Most business email falls under correspondence: administrative (GR1000-26a, 4 years), general (GR1000-26b, 2 years), routine (GR1000-26c, AV), or transitory information (GR1000-50, AV). VERIFIED.
- **Recommended practice.** Classify at the mailbox or folder level instead of message by message. Keep the official copy in one system. Apply holds at the account level when litigation starts. Do not let mailbox auto-delete run on accounts under hold.
- **Requires review.** Whether a district may rely on default "delete after N days" settings for the AV and transitory series. District counsel decides.

## Microsoft Teams, SharePoint and OneDrive
- **Legal requirement.** Chats, channel posts, meeting recordings and files are records when they document district business. Meeting recordings of the **board's** open meetings follow GR1000-03c–f. Teams meetings of staff follow GR1000-32 (staff minutes, AV) or the series for their content. VERIFIED (series text).
- **Recommended practice.** Use Microsoft Purview retention labels mapped to series numbers, label SharePoint libraries by series, and treat OneDrive as personal work space, not the official repository. Export holds through eDiscovery, not by copying files.
- **Unverified.** Product-specific capabilities and licensing (Purview, eDiscovery tiers) change often and were not checked. UNVERIFIED.

## Google Workspace
- **Legal requirement.** Same as above: Gmail, Chat, Drive and Meet content is retained by content. VERIFIED (principle).
- **Recommended practice.** Use Google Vault retention rules and holds mapped to series. Keep official records in shared drives owned by the district, not in personal My Drive.
- **Unverified.** Vault features by edition were not checked. UNVERIFIED.

## Text messages and personal devices
- **Legal requirement.** Official-business texts are public information on any device (§552.002(a-2)). The employee must forward or preserve them (§552.004(b)). VERIFIED.
- **Recommended practice.** Give staff a district channel (for K12 Stack, in-app messaging that is retained and exportable) and a simple way to forward texts. Cover personal devices in the records policy and in exit checklists (§552.233 says employees have no property right in public information). 

## Social media
- **Legal requirement.** Content created or received may be a record and is retained by content and function (SD introduction). Public relations material: GR1000-33 (2 years). Images and recordings: GR1000-37 (AV). VERIFIED.
- **Recommended practice.** Archive official accounts with a capture tool, including comments the district deletes or hides.

## Digital video and audio
| Content | Series | Retention period | Status |
|---|---|---|---|
| Board open meeting recordings | GR1000-03c | PERMANENT. | VERIFIED |
| Board workshop recordings (as described) | GR1000-03d | 2 years. | VERIFIED |
| Certified recordings of closed meetings | GR1000-03f | 2 years. (Gov't Code §551.104(a)) | VERIFIED |
| General surveillance video | GR1075-25 | AV. Keep longer when needed as evidence (see remarks). | VERIFIED |
| School bus video, no incident | SD3500-09a | AV. TSLAC "strongly urges" a minimum (see remarks). | VERIFIED |
| School bus video, incident | SD3500-09b | 30 days after incident resolved or verdict is rendered. | VERIFIED |
| Special education classroom video and audio | SD3250-03 | 3 months. | VERIFIED |

## Mobile devices
- **Legal requirement.** District-issued and personal devices are covered when they hold official business (§552.002(a-2)). VERIFIED.
- **Recommended practice.** Mobile device management that can preserve a device under hold. Wipe on return only after a records check.

## ERP and student information systems
- **Legal requirement.** The data in the system takes the period of the series it represents (for example grade books SD3325-02; academic achievement records SD3200-01a PERMANENT). The system itself is governed by GR Part 5: databases (GR5800-04) must remain usable until transferred to a new system or their retention period is met; audit trail records (GR5800-01) until audit requirements are met; system security records (GR5825-01a/b). VERIFIED (series text; GR5800-04 period text abridged, REQUIRES REVIEW).
- **Recommended practice.** A system cannot purge a table on a schedule unless each row maps to one series and one trigger date. Store `series_number` and `trigger_date` on records that will ever be destroyed. Plan exports before retiring a system (GR5800-03, -06, -08 tie hardware, software and technical documentation retention to the life of the records).

## CMMS and operational platforms
Work orders: GR1075-19 (2 years) and, for buses, SD3500-07b (2 years). Maintenance and inspection records: GR1075-18a/b (REQUIRES REVIEW: several sub-items). Construction: GR1075-16a (LA + 10 years). VERIFIED unless noted.

## Cloud applications
- **Legal requirement.** A vendor holding district records holds them for the district. A person under contract may not deny the district access to its electronically stored records (LGC §205.009, heading read; text REQUIRES REVIEW). Records the district funds or has a right of access to are public information (§552.002(a)(2)). VERIFIED.
- **Recommended practice.** Contracts should require: return or export of all records in a usable format at the end of the contract; no deletion before the district approves; support for holds; certified destruction on request.

## AI-generated records
See [10-ai-records-governance.md](10-ai-records-governance.md).
