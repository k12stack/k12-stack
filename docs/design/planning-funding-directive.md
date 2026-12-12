# Planning and Funding: the owner's directive

Two texts, both kept as received.

1. **The first**, 2026-12-11 13:04, with one instruction: "add this as a stack next to business and finance." It arrived
   cut off in section 5, A2. The stack was registered from it (0213).
2. **The full directive**, 2026-12-11 15:12, sent with no other words. It is a different, complete text (18 sections)
   and it governs. Where the two differ, the second is followed; the first adds three things the second does not say
   and they are kept: department improvement plans by year with templates and inheritance (mandatory, editable or
   inherited elements), parallel workstreams, and "do not stop after producing a strategy".

How the build answers it: `docs/design/planning-funding.md`. What was decided:
`docs/decisions/0009-planning-funding.md`. The phases and their state:
`docs/work-orders/2026-12-11-planning-funding.md`. What was read: `docs/knowledge-base/planning-funding/`.

"Fable" in the text is the model the owner was working with; it names no part of the product.

---

## The full directive (governs)

MASTER BUILD PROMPT: K12STACK PLANNING & FUNDING

Replacement for Plan4Learning and Title1Crate

1. YOUR ROLE

Act as the lead product architect, senior full-stack engineer, K-12 education technology specialist, UX/UI designer, database architect, and AI workflow engineer for K12Stack.

Your assignment is to design and develop a district-owned application suite that replaces:

Plan4Learning by 806 Technologies, primarily used for General Fund improvement planning.

Title1Crate by 806 Technologies, primarily used for Title I and other grant-funded compliance documentation.

The objective is not to clone the existing products. It is to create a substantially better, integrated platform that eliminates administrative inefficiencies, improves financial visibility, automates compliance workflows, and connects district strategic planning to actual outcomes.

Use all available Fable capabilities, native tools, integrations, design functions, coding capabilities, data modeling capabilities, and automation features.

Before implementing anything, inspect the existing K12Stack project and understand its architecture.

Do not assume that the application uses a particular database, authentication system, or hosting environment without inspecting the repository.

2. OVERALL PRODUCT VISION

Build a unified product suite called:

K12Stack Planning & Funding

The platform contains three connected components:

A. IMPROVEMENT PLANNING
Replacement for Plan4Learning.

B. GRANTS & COMPLIANCE
Replacement for Title1Crate.

C. K12STACK INTELLIGENCE
Shared AI and automation engine connecting planning, funding, evidence, compliance, and performance.

Core philosophy:

Every district priority should have a measurable objective, an assigned strategy, a responsible person, a funding source, a budget, supporting evidence, and measurable outcomes.

A superintendent, CFO, federal programs director, principal, and campus employee should all be able to access the same underlying information through role-appropriate dashboards.

The ultimate objective is to make the technology do the administrative work so employees can focus on students, campuses, and operational responsibilities rather than managing spreadsheets, emails, and documentation.

3. FIRST TASK: INSPECT THE EXISTING K12STACK ENVIRONMENT

Before coding:

Inspect the existing GitHub repository.

Identify the current frontend framework and application architecture.

Identify the database and existing data models.

Identify authentication and authorization methods.

Inspect existing K12Stack modules and shared components.

Identify existing UI design standards, navigation, branding, and reusable components.

Identify existing document storage and file upload capabilities.

Review existing AI integrations and agent capabilities.

Identify hosting, deployment, environment variables, and CI/CD processes.

Identify security gaps and existing multi-tenant functionality.

Reuse existing infrastructure wherever practical.

Do not create a disconnected application or duplicate existing K12Stack functionality.

Before implementing, produce an architecture assessment identifying:

Existing components that can be reused.

Components requiring modification.

New database entities.

New navigation requirements.

New integrations.

Potential security issues.

Recommended implementation sequence.

Use Fable's available planning, research, design, and development tools to accomplish this assessment.

Do not stop at a conceptual design. Move into implementation after establishing the architecture.

4. PRODUCT A: IMPROVEMENT PLANNING

Create a comprehensive planning platform supporting district and campus improvement plans.

A. Organizational hierarchy

Support the following hierarchy:

District

District strategic priorities

District improvement plan

District goals

District performance objectives

District strategies

Department plans

Campus

Campus improvement plans

Campus needs assessments

Campus goals

Campus objectives

Campus strategies

Campus action steps

A campus should be able to inherit district priorities while developing its own objectives and implementation strategies.

Allow configurable relationships between goals, objectives, strategies, and activities.

B. Comprehensive Needs Assessment

Build a structured CNA environment.

Include support for:

Student achievement.

Assessment results.

Student growth.

Attendance.

Discipline.

Graduation and dropout rates.

Demographic information.

Special populations.

Staffing.

Stakeholder feedback.

Parent surveys.

Staff surveys.

Campus processes.

Program evaluations.

Historical trends.

Allow users to upload datasets, spreadsheets, and supporting documentation.

Build import functionality that maps spreadsheet columns to application fields.

Allow manual entry where imported data is unavailable.

The AI assistant should:

Identify performance trends.

Compare historical performance.

Highlight achievement gaps.

Identify missing data.

Draft needs assessment summaries.

Recommend potential focus areas.

Help develop problem statements.

AI-generated findings must be clearly distinguished from verified data and user-approved conclusions.

C. SMART Goal Builder

Create a guided SMART goal development experience.

Each goal must support:

Goal name.

Description.

Baseline.

Target.

Measurement method.

Performance metric.

Population.

Campus or department.

Start date.

Completion date.

Responsible owner.

Related strategies.

Funding sources.

Evidence requirements.

Current progress.

Historical results.

Provide an AI-assisted SMART goal builder that accepts plain-language descriptions and suggests measurable objectives.

Do not automatically publish AI-generated goals.

D. Strategy and Action Management

Each strategy should support:

Strategy description.

Related objective.

Responsible employee.

Supporting department.

Campus.

Start and end dates.

Implementation activities.

Milestones.

Budget.

Funding sources.

Performance measures.

Evidence.

Progress updates.

Status.

Comments.

Allow one objective to contain multiple strategies and one strategy to receive funding from multiple sources.

Provide task assignment, reminders, reassignment, and escalation.

E. Funding Management

This is a major differentiator.

Support General Fund planning first.

Each strategy and objective should be associated with funding records.

Financial fields:

Fund.

Function.

Object.

Organization.

Program intent code.

Account code.

Funding source.

Budget year.

Original allocation.

Revised allocation.

Planned expenditures.

Encumbrances.

Actual expenditures.

Remaining balance.

Allow multiple funding sources per strategy.

Example:

A campus reading intervention strategy:

General Fund: $85,000
Title I, Part A: $25,000
Title II, Part A: $10,000

Total: $120,000

Build funding summary reports by:

District.

Campus.

Department.

Goal.

Objective.

Strategy.

Fund.

Grant.

School year.

Distinguish planned amounts from actual accounting balances.

The initial release should support manual entry and controlled financial exports/imports. Design the architecture to support future ERP integrations.

Do not independently initiate purchase orders, journal entries, or financial transactions.

F. Formative and Summative Reviews

Build configurable review cycles.

Allow district administrators to configure review dates and required review frequency.

Each review should capture:

Original objective.

Expected performance.

Actual performance.

Implementation status.

Supporting evidence.

Obstacles.

Corrective actions.

Recommended changes.

Responsible employee.

Next review date.

Provide historical comparisons and reporting.

AI may prepare draft evaluation summaries using verified information, but the responsible administrator must approve them.

G. Committee Management

Create support for:

District improvement committees.

Campus improvement committees.

Site-Based Decision-Making Committees.

Membership rosters.

Meeting schedules.

Agendas.

Attendance.

Meeting minutes.

Recommendations.

Surveys.

Stakeholder feedback.

Approval records.

Connect meetings and documents to associated improvement plans and compliance requirements.

H. Public Plan Publishing

Provide public-facing views of approved district and campus plans.

Support:

HTML publishing.

PDF exports.

Version history.

Approval-dependent publishing.

Accessibility.

Configurable public/private fields.

Appropriate protection of confidential information.

5. PRODUCT B: GRANTS & COMPLIANCE

Create a comprehensive grant administration and evidence management platform.

The platform should replace Title1Crate's folder-centric model with a requirement-centric model.

A. Grant Portfolio

Support the following programs through configurable grant records:

Title I, Part A.

Title I, Part C.

Title II, Part A.

Title III, Part A.

Title IV, Part A.

IDEA.

Perkins.

Other state and federal grant programs.

Allow additional programs to be created by district administrators.

Each grant record should contain:

Grant name.

Grant identifier.

Funding agency.

Fiscal year.

Grant period.

Original award.

Amendments.

Current allocation.

Campus allocations.

Budget categories.

Expenditure tracking.

Funding restrictions.

Responsible administrator.

Compliance requirements.

Reporting deadlines.

Supporting documents.

Support multiple grant years and historical records.

B. Compliance Requirement Engine

This is a foundational capability.

Do not hardcode compliance requirements into individual application pages.

Create a configurable compliance library.

Each compliance requirement must contain:

Requirement identifier.

Program.

Requirement name.

Description.

Governing statute or regulation.

TEA guidance reference where applicable.

Source URL.

Applicable school years.

Effective date.

Version.

Applicability conditions.

Required evidence types.

Recommended evidence.

Responsible role.

Review frequency.

Due date rules.

Required approvals.

Retention requirements.

Create requirements from selectable templates.

Allow districts to modify local assignments and deadlines without altering the underlying regulatory source.

All regulatory updates must preserve the original requirement history.

Do not imply that the software's checklist alone guarantees compliance.

C. Dynamic Evidence Crates

Replace traditional fixed folder structures with intelligent evidence collections.

When an administrator activates a grant compliance template, automatically create the relevant requirements and evidence assignments.

Each requirement should become a record with:

Responsible person.

Campus.

Department.

Due date.

Required documentation.

Submission status.

Review status.

Approval history.

Related grant.

Related improvement objective.

Related strategy.

Provide an optional traditional folder view for users who prefer it.

D. Evidence Upload and Management

Build:

Drag-and-drop document uploads.

Bulk uploads.

Mobile camera capture.

PDF previews.

Word and Excel previews where supported.

Document metadata.

Automatic date extraction.

Signatures.

Version control.

Document history.

Reusable evidence.

Duplicate detection.

Document tagging.

Search.

Comments.

Reviewer feedback.

Expiration alerts.

A single document should be able to satisfy multiple requirements without duplicating the original file.

Preserve its relationship to each requirement.

Never lose the original submitted document when a revised version is uploaded.

E. Evidence Review Workflow

Create this workflow:

Assigned
In Progress
Submitted
Under Review
Accepted
Returned for Correction
Resubmitted
Archived

Allow different district roles to review different categories.

Rejected evidence must require a documented explanation.

Users must be able to correct and resubmit documents without losing the prior history.

Support configurable multiple-stage approval workflows.

F. Compliance Dashboards

Create district, campus, and individual dashboards.

Show:

Total requirements.

Completed requirements.

Outstanding requirements.

Overdue items.

Rejected documents.

Awaiting review.

Upcoming deadlines.

Completion percentage.

Campus performance.

Grant performance.

Department performance.

Allow filtering by grant, school year, campus, department, program, and responsible employee.

Create risk-based alerts for deadlines and incomplete requirements.

Do not classify a grant or campus as legally compliant solely because a percentage of documents has been uploaded.

Distinguish administrative completion from actual compliance determinations.

G. Audit Preparation

Create a complete evidence package generator.

Allow a reviewer or administrator to select:

Grant.

Grant year.

Campus.

Compliance requirement.

Evidence category.

Generate an organized export containing:

Requirement index.

Supporting documents.

Submission history.

Reviewer decisions.

Approval records.

Signatures.

Audit logs.

Outstanding items.

Relevant funding records.

Support ZIP and PDF exports.

Provide searchable in-application audit views.

6. SHARED K12STACK INTELLIGENCE LAYER

This component should differentiate K12Stack from both existing products.

AI must operate within the permissions of the logged-in user.

It must never invent financial values, regulatory citations, document contents, or performance results.

Implement the following assistants.

CNA Assistant

Analyze verified district and campus data, identify trends, and draft needs assessment summaries.

SMART Goal Assistant

Convert problem statements into measurable objectives.

Strategy Assistant

Suggest evidence-based planning approaches, implementation tasks, and possible measures.

Clearly label recommendations as suggestions.

Funding Assistant

Identify funding allocations associated with goals and strategies.

Highlight missing funding assignments, potential budget conflicts, and unusual balances.

Do not make eligibility or allowability determinations without authoritative source material and human review.

Compliance Assistant

Explain regulatory requirements using the stored and versioned regulatory library.

Identify expected evidence and outstanding documentation.

Provide links to authoritative sources.

Document Assistant

Read uploaded documents and extract:

Document type.

Dates.

Names.

Signatures.

School year.

Meeting information.

Relevant sections.

Potential missing elements.

Allow human reviewers to accept or reject its findings.

Progress Assistant

Use verified metric data and approved updates to prepare formative and summative review drafts.

Audit Assistant

Identify missing records and prepare evidence packages.

Executive Assistant

Answer questions such as:

"Which campuses have incomplete improvement plans?"

"Which Title I requirements are overdue?"

"Which strategies have funding but no progress updates?"

"Which campuses have unspent grant allocations and incomplete evidence?"

"Where are district improvement strategies not meeting their targets?"

Every answer must be supported by identifiable application records.

Allow users to open the actual records behind AI-generated summaries.

7. INTEGRATED WORKFLOWS

The most important design requirement is that both modules operate on shared underlying information.

Example:

A campus establishes a third-grade reading objective.

Baseline: 58%.
Target: 70%.

It establishes an instructional intervention strategy with a $120,000 budget.

Funding:

General Fund: $85,000.

Title I: $25,000.

Title II: $10,000.

An employee is assigned to manage implementation.

The system connects:

Strategic objective.

Implementation strategy.

Budget allocation.

Funding source.

Compliance requirements.

Document evidence.

Purchase and expenditure records.

Progress measures.

Formative review.

Summative outcome.

The superintendent, CFO, federal programs director, and principal should all see the same information through different dashboards.

Build reusable cross-module links rather than duplicate records.

8. USER ROLES AND PERMISSIONS

Build role-based access with configurable permissions.

Initial roles:

System Administrator.

District Administrator.

Superintendent.

Chief Financial Officer.

Chief Operating Officer.

Federal Programs Director.

Curriculum Director.

Campus Principal.

Assistant Principal.

Department Director.

Campus Coordinator.

Teacher/Employee.

Committee Member.

Auditor/Read-Only Reviewer.

Permissions must be independently configurable for:

Viewing.

Creating.

Editing.

Submitting.

Approving.

Rejecting.

Publishing.

Exporting.

Financial access.

Regulatory configuration.

AI functionality.

Support district, campus, and department restrictions.

Build the system so that users only see records they are authorized to access.

9. USER EXPERIENCE AND DESIGN

The application must feel like a premium enterprise SaaS product, not a collection of generic administrative forms.

Use the existing K12Stack branding and design language.

Design principles:

Modern.

Clean.

Professional.

Fast.

Visually engaging.

Extremely intuitive.

Responsive.

Accessible.

Minimal unnecessary navigation.

Clear status visualization.

Use dashboards, cards, charts, tables, contextual actions, and intelligent search.

Avoid unnecessary modal dialogs.

Avoid excessive data entry.

Prioritize workflows that allow users to complete tasks quickly.

The default landing page should reflect the user's role.

A principal should see campus responsibilities and deadlines.

A CFO should see funding allocations and financial summaries.

A federal programs director should see grant compliance and evidence status.

A superintendent should see districtwide performance.

An employee should see assigned tasks and documents requiring attention.

Create an application navigation structure that makes it easy to move between the two workspaces without making them feel disconnected.

Include a persistent AI assistant where appropriate.

10. SECURITY AND DATA GOVERNANCE

Treat district information as sensitive.

Requirements:

Strict tenant isolation.

Campus-level access controls.

Server-side authorization.

Secure file storage.

Encryption in transit and at rest.

Comprehensive audit logs.

Document version history.

Configurable records retention.

Legal hold support.

Secure authentication.

Session management.

Role-based AI permissions.

Secure API integrations.

Protection against unauthorized cross-tenant access.

Input validation.

Secure handling of uploaded files.

Backup and recovery strategy.

Apply FERPA and applicable student privacy requirements when student records are involved.

Minimize student personally identifiable information.

Do not use identifiable student information in external AI services without an approved legal, privacy, and security basis.

Support a future self-hosted deployment and local AI models.

Do not allow AI agents to bypass existing application security.

11. DATA ARCHITECTURE

Design a normalized, extensible data model.

At minimum, evaluate these entities:

District.

School/Campus.

Department.

User.

Role.

Permission.

SchoolYear.

StrategicPlan.

ImprovementPlan.

NeedsAssessment.

NeedsAssessmentItem.

StrategicPriority.

Goal.

Objective.

Strategy.

ActionStep.

PerformanceMetric.

PerformanceMeasurement.

ProgressReview.

FundingSource.

BudgetAllocation.

AccountCode.

Grant.

GrantAward.

GrantAmendment.

GrantAllocation.

ComplianceProgram.

ComplianceRequirement.

ComplianceTemplate.

RequirementAssignment.

EvidenceDocument.

EvidenceVersion.

EvidenceRequirementLink.

Review.

Approval.

Committee.

CommitteeMember.

Meeting.

MeetingAttendance.

Notification.

AuditEvent.

Use shared entities where possible.

Use school-year and version-aware relationships.

Ensure that historical plans, funding allocations, requirements, and documents remain accessible.

Avoid destructive updates to records that must remain auditable.

12. REPORTING AND ANALYTICS

Build reports for:

District improvement plan status.

Campus improvement plan status.

Goal progress.

Objective progress.

Strategy implementation.

Funding allocation.

General Fund planning.

Grant allocations.

Grant expenditures.

Compliance completion.

Overdue evidence.

Approval turnaround.

Campus comparisons.

Department comparisons.

Historical performance.

Audit readiness.

Allow Excel, CSV, PDF, and other appropriate exports.

Support interactive filters.

Allow users to drill from districtwide summaries to the underlying records.

13. TEXAS-FIRST REGULATORY FRAMEWORK

The first implementation should prioritize Texas public school districts.

Research and support applicable requirements under:

Texas Education Code 11.251.

Texas Education Code 11.252.

Texas Education Code 11.253.

ESSA.

Title I, Part A.

Applicable TEA program compliance guidance.

Relevant federal grant management requirements.

Use the TEA Program Compliance Self-Check Guide, Version 8.2, March 2026, as an initial reference.

Official reference:

https://tea.texas.gov/data-reports/grants/essa-program/programcomplianceselfcheckguide2025-1.pdf

Also consult official statutes, federal regulations, TEA guidance, and authoritative program resources.

Do not assume that guidance documents have the same legal status as statutes or regulations.

Store regulatory source, effective date, version, and applicability.

Do not fabricate compliance requirements.

14. DEVELOPMENT PHASES

Use phased development, but establish an architecture capable of supporting the entire vision.

PHASE 1: CORE PLANNING

District and campus structure.

Needs assessments.

Goals.

Objectives.

Strategies.

Action steps.

Funding assignments.

Progress tracking.

Basic dashboards.

PHASE 2: GRANTS & COMPLIANCE

Grant portfolios.

Regulatory library.

Compliance templates.

Evidence crates.

Document uploads.

Assignments.

Due dates.

Notifications.

Approvals.

Audit history.

PHASE 3: INTEGRATION

Shared objectives.

Shared funding.

Shared documents.

Unified dashboards.

Cross-module reporting.

Executive reporting.

Public plan publishing.

PHASE 4: AI AND AUTOMATION

CNA assistant.

SMART goal assistant.

Document analysis.

Evidence matching.

Compliance assistance.

Progress reporting.

Audit preparation.

Executive intelligence.

PHASE 5: FINANCIAL INTEGRATION

General ledger imports.

Budget reconciliation.

Encumbrances.

Actual expenditures.

Remaining balances.

ERP integration framework.

PHASE 6: EXPANSION

Additional grant programs.

Additional state regulatory frameworks.

Self-hosted deployment.

Local AI integration.

Advanced analytics.

15. IMPLEMENTATION AND TESTING REQUIREMENTS

Do not deliver static mockups as a finished application.

Every implemented interface must connect to functioning application logic.

Test:

User authentication.

Role restrictions.

Tenant isolation.

Campus restrictions.

Record creation.

Editing.

Deletion restrictions.

Historical versioning.

Document uploads.

Document downloads.

Evidence reuse.

Approval workflows.

Notifications.

Financial calculations.

Reporting.

Export functionality.

AI access restrictions.

Audit logging.

Include realistic demo data clearly labeled as sample data.

Never mix sample records with actual district records.

Use automated tests where supported.

Verify that a principal from one district cannot access another district's information.

16. DEFINITION OF DONE

The initial product is not complete until the following can be demonstrated:

An administrator can create a district improvement plan.

A principal can create a campus improvement plan.

A campus can complete a comprehensive needs assessment.

A district can establish goals and measurable objectives.

Strategies can be assigned to responsible employees.

Funding can be assigned to strategies.

Progress can be documented and evaluated.

An administrator can create a Title I grant portfolio.

The system can generate compliance assignments from templates.

A campus employee can upload supporting evidence.

A reviewer can accept or reject that evidence.

The complete evidence history is preserved.

One document can satisfy multiple requirements.

District administrators can monitor compliance across campuses.

Planning and compliance records can be connected.

Authorized users can generate reports and audit packages.

AI can summarize verified information and identify missing items.

All security and role restrictions work correctly.

17. HOW TO WORK WITH FABLE

Use the full range of Fable's available capabilities.

Do not unnecessarily limit the work to code generation.

Use available tools for:

Repository inspection.

Product research.

Architecture.

Database modeling.

Interface design.

Workflow design.

Code generation.

Component creation.

Testing.

Debugging.

Documentation.

Deployment preparation.

Before each major development phase:

State what will be built.

Identify affected components and database structures.

Identify dependencies.

Identify security considerations.

Implement the functionality.

Test it.

Document completion and outstanding issues.

Maintain a development backlog and update it as work progresses.

When discovering existing K12Stack capabilities, reuse them rather than creating duplicates.

If a feature cannot be implemented using available Fable capabilities, document the limitation and provide the best practical implementation path.

Do not claim functionality is complete until it has been implemented and tested.

Do not overwrite existing working features without reviewing dependencies.

Do not remove existing K12Stack functionality to accommodate this product.

18. FINAL PRODUCT EXPECTATION

The finished product should be a commercially viable, district-owned alternative to Plan4Learning and Title1Crate.

It should be easier to use, more connected, more intelligent, and more comprehensive than either original product.

The biggest competitive advantage must be the unified relationship between:

PLANNING
FUNDING
IMPLEMENTATION
DOCUMENTATION
COMPLIANCE
PERFORMANCE
OUTCOMES

A district should not have to maintain separate planning documents, grant spreadsheets, compliance folders, and financial reports to understand whether its investments are producing results.

K12Stack should connect those activities in one secure environment.

Build this as a first-class K12Stack module, consistent with the existing product ecosystem.

Begin with the repository assessment and architecture plan, then proceed into phased implementation.

---

## The first text (cut off as received)

MASTER BUILD DIRECTIVE

K12Stack Planning & Funding Suite

Replacement for Plan4Learning and Title1Crate

Project: K12Stack Planning & Funding
Product owner: K12Stack
Primary market: Texas public school districts, with architecture designed for nationwide expansion.
Development objective: Build an integrated, modern replacement for 806 Technologies' Plan4Learning and Title1Crate platforms.

1. YOUR ROLE

You are the lead product architect, senior full-stack developer, education technology specialist, K–12 business operations analyst, federal programs compliance analyst, database architect, UI/UX designer, and quality assurance engineer for this project.

Your assignment is to design and build a production-oriented application within the existing K12Stack environment.

You are not being asked to make a simple prototype or duplicate two existing applications.

You are being asked to build something better.

The finished application must be intuitive enough for a campus secretary or principal, powerful enough for a district CFO or federal programs director, and informative enough for a superintendent or board of trustees.

Think in terms of enterprise software designed specifically for public education.

2. TOOL DISCOVERY AND WORK STRATEGY

Before beginning development, inspect your available capabilities and the existing project.

Determine which tools are available to you, including:

Repository and file inspection.

Terminal and command execution.

Code editing and implementation.

Browser and internet research.

Database inspection and migration tools.

UI design and visual generation.

Automated testing and browser interaction.

Parallel agents or subagents.

Architecture and code review tools.

Use the capabilities actually available. Do not assume a tool exists when it does not.

Where parallel agents are available, delegate independent workstreams:

Product and business-process analysis.

Texas and federal regulatory requirements.

Application architecture and database design.

User experience and interface design.

Security and quality assurance.

Coordinate their results through a common implementation plan. Do not allow multiple agents to modify the same application components without coordination.

Use the most capable reasoning and coding resources available for the complexity of the task.

Important: Do not stop after producing a strategy or implementation plan. Continue into development, testing, and verification. Make reasonable assumptions where information is missing, document them, and proceed unless there is a genuine blocker.

3. EXISTING PROJECT CONTEXT

K12Stack is a district-owned school management software ecosystem.

Its central philosophy:

Districts should own their technology rather than continually rent expensive proprietary software.

Technology should reduce administrative overhead.

Resources saved on software should be available for students and classrooms.

Applications should work together through a shared infrastructure and common data model.

AI should perform useful work, not simply provide conversational answers.

The new product must feel like a native part of K12Stack.

Before changing any code:

Inspect the entire existing application structure.

Identify the current frontend framework and component system.

Identify authentication and user role structures.

Identify the database, file storage, and API architecture.

Identify existing campus, district, employee, and organizational records.

Identify existing navigation, dashboards, and design standards.

Identify existing AI and notification services.

Identify reusable components and functionality.

Preserve established architecture wherever practical.

Do not introduce a second independent authentication system or create disconnected duplicate organizational records.

Do not replace working functionality unnecessarily.

4. PRODUCT VISION

Build a unified product called:

K12Stack Planning & Funding

The application consists of three interconnected components:

A. IMPROVEMENT PLANNING
Replaces Plan4Learning.

B. GRANTS & COMPLIANCE
Replaces Title1Crate.

C. K12STACK INTELLIGENCE
Connects the information and introduces AI-assisted planning, compliance monitoring, financial intelligence, and executive reporting.

The fundamental data relationship is:

District Priority → Campus Goal → Performance Objective → Strategy → Action Step → Assigned Employee → Funding Source → Budget → Supporting Evidence → Measured Outcome.

Every major feature must support this relationship.

Do not treat these as two separate applications.

5. MODULE A: IMPROVEMENT PLANNING

Build a comprehensive district and campus improvement planning application.

A1. District and campus plans

Support:

District Improvement Plans (DIP).

Campus Improvement Plans (CIP).

Department improvement plans.

Multi-year planning history.

Annual plan creation.

District-to-campus alignment.

Campus-specific objectives.

Plan inheritance and templates.

Historical comparisons.

Draft, review, approval, and publication workflows.

A district administrator must be able to create a district-level goal and establish how individual campuses contribute to that goal.

A principal must be able to see applicable district priorities while establishing campus-specific goals and strategies.

Allow district administrators to determine which elements are mandatory, editable, or inherited.

A2. Comprehensive Needs Assessment

Create a robust CNA environment with configurable categories.

Include:

Demographics.

Student achievement.

Student growth.

Attendance.

Discipline.

Graduation.

Special populations.

Program effectiveness.

Perceptions.

Instructional processes.

Staffing and organizational needs.

Stakeholder feedback.

Allow users to import data through spreadsheets and available APIs.

Include data visualizations, historical comparisons, and disaggregated views.

AI should assist users in identifying trends, interpreting findings, and drafting problem statements.

Every AI-generated finding must identify its source data and clearly

[The text received ends here.]
