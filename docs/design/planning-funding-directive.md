# Planning and Funding: the owner's directive

Received 2026-12-11 with one instruction: "add this as a stack next to business and finance."

**The text arrived cut off.** It stops in the middle of a sentence in section 5, A2 (Comprehensive Needs Assessment).
The rest of Module A, all of Module B (Grants and Compliance), all of Module C (K12Stack Intelligence) and anything
after them were not received. Nothing has been designed from the missing part, and nothing may be guessed from it.

How the build answers it: `docs/work-orders/2026-12-11-planning-funding.md`. What was decided:
`docs/decisions/0009-planning-funding.md`. Kept as received, below the line.

---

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
