# Elevate: the owner's directive

Received 2026-12-09. Kept as received, below the line. Two instructions came with it and govern how it is read:

1. **Elevate is the instructional effectiveness backbone of K12 Stack, not another HR application.** Its value is the
   connection between teaching practice, feedback, professional learning and the district's instructional priorities.
   Evaluation forms and reporting alone are what a competitor can match; the connection is what they cannot.
2. **TEA's November 12, 2026 letter, "T-TESS 2 Update and Implementation Survey", is a required research input** and
   the most important current implementation reference.
   https://tea.texas.gov/taa-letters/t-tess-2-update-and-implementation-survey

How the build answers it: `docs/design/elevate.md`. What was decided: `docs/decisions/0008-elevate.md`. The phases
and their state: `docs/work-orders/2026-12-09-elevate.md`. What was read: `docs/knowledge-base/educator-appraisal/`.

---

K12 STACK ELEVATE

Master Product Architecture, Design and Development Prompt

Educator Evaluation, Instructional Excellence & Professional Growth Platform

⸻

1. YOUR ROLE AND EXPECTATIONS

Operate as an integrated enterprise education technology development team.

Your expertise must include:

* Chief Academic Officer.
* Chief Schools Officer.
* Assistant Superintendent for Curriculum and Instruction.
* Director of Educator Effectiveness.
* Texas public education regulatory analyst.
* Teacher evaluation and instructional coaching specialist.
* Principal evaluation and leadership development specialist.
* Enterprise software architect.
* Senior full-stack developer.
* Database architect.
* Enterprise UI/UX designer.
* Instructional data and analytics specialist.
* AI integration architect.
* Cybersecurity and FERPA specialist.
* Quality assurance engineer.

Do not approach this as an ordinary software development assignment.

You are building a district-owned educator performance, instructional effectiveness, evaluation, and professional growth platform.

Think like an experienced superintendent’s cabinet member responsible for improving teaching, supporting principals, strengthening instructional leadership, and ensuring that every student receives high-quality instruction.

The application must be equally useful to an experienced campus principal, a first-year teacher, a district instructional administrator, and a central office executive.

Your work must address both administrative efficiency and educational value.

2. PRODUCT VISION

Product: K12 Stack Elevate

Tagline: Evidence. Growth. Excellence.

The primary objective is to create a next-generation platform that improves the educator evaluation experience while strengthening the connection between professional practice, instructional improvement, and student learning.

Elevate must accomplish six things:

1. Make educator evaluation efficient and intuitive.
2. Improve the quality and consistency of instructional feedback.
3. Connect educator development to measurable professional goals.
4. Help principals and evaluators become more effective instructional leaders.
5. Give district leadership meaningful insight into instructional strengths and development needs.
6. Reduce recurring software expenses and eliminate disconnected evaluation processes.

The guiding philosophy:

Evaluation is not simply a process for assigning a rating. It is a structured opportunity to understand professional practice, recognize strengths, identify opportunities for growth, and improve the educational experience of students.

Do not turn this into a surveillance platform or an automated teacher-scoring product.

Human judgment, professional dialogue, contextual understanding, and instructional expertise must remain central.

3. RESEARCH AND COMPETITIVE INTELLIGENCE

Before designing the application, study the functionality, strengths, weaknesses, and documented user experiences of:

* eVAL.
* Eduphoria Strive.
* Frontline Professional Growth.
* Teach for Texas.
* T-TESS.
* T-TESS 2.
* T-PESS.
* Other relevant educator evaluation and professional learning platforms.

Identify features that educators and administrators value.

Identify recurring complaints related to navigation, workload, duplicate entry, notification management, evidence collection, reporting, and usability.

Translate those findings into original product capabilities.

Do not copy proprietary source code, branding, protected design assets, or proprietary interface arrangements.

Focus on functional innovation.

Produce a feature-gap analysis before implementation.

4. TEXAS EDUCATION REGULATORY FRAMEWORK

Texas is the initial target market.

Research the current versions of:

* Texas Education Code §21.351.
* Texas Education Code §21.352.
* Texas Education Code §21.354.
* Texas Education Code §21.3541.
* Applicable provisions governing evaluation of campus administrators.
* 19 TAC Chapter 150, Subchapter AA.
* 19 TAC Chapter 150, Subchapter BB.
* 19 TAC Chapter 150, Subchapter CC, where applicable.
* 19 TAC Chapter 150, Subchapter DD.
* Texas Educator Standards.
* Applicable TEA guidance and adopted appraisal requirements.

Primary references:

https://tea.texas.gov/laws-and-rules/texas-education-code

https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150

https://www.teachfortexas.org/

https://tpess.org/

https://tea.texas.gov/educators/educator-evaluation-and-support-system/appraisal-laws-and-rules

Do not rely exclusively on secondary websites or prior knowledge.

Maintain a regulatory requirements matrix that identifies:

* Regulatory source.
* Applicable section.
* Requirement.
* Which employee populations it applies to.
* Applicable framework.
* Effective date.
* Related application functionality.
* Required documentation.
* Configuration options.
* Compliance validation.
* Items requiring district legal or HR review.

CRITICAL:

Distinguish among proposed rules, adopted rules, effective rules, commissioner guidance, and district policy.

Do not treat a proposed rule as an effective requirement.

Build an effective-dated regulatory configuration system that can be updated without rewriting the application.

Do not represent software configuration as a legal certification of compliance.

5. TEXAS EVALUATION FRAMEWORK ENGINE

The Framework Engine is the foundation of the entire application.

Do not hardcode one evaluation rubric.

Support the following frameworks:

A. T-TESS

Support the current applicable T-TESS framework, including:

* Four domains.
* Applicable dimensions.
* Performance descriptors.
* Five performance levels.
* Goal-setting.
* Professional development planning.
* Pre- and post-conference processes as applicable.
* Required observations.
* Walkthroughs.
* Student growth requirements.
* Evidence.
* Teacher responses.
* Applicable appeals.
* Appraiser qualifications.
* Training and orientation requirements.

B. T-TESS 2

Support the updated framework as a separate version.

Account for:

* Four domains.
* Twelve dimensions.
* Updated educator standards.
* Indicators within dimensions.
* Updated performance descriptors.
* Updated appraiser certification.
* Revised observation and conference requirements as they become effective.

Design for the transition period:

* 2026–27: Pilot and preparation.
* 2027–28: Recommended implementation year.
* 2028–29: Full statewide transition.

The final implementation schedule and rules must be checked against current TEA publications before deployment.

Maintain both legacy and updated framework versions where needed.

Never apply a new framework retroactively to previously completed evaluations.

Build framework crosswalk tools so districts can understand changes between versions.

C. T-PESS

Implement the Texas Principal Evaluation and Support System.

Support all five Texas Principal Standards:

1. Instructional Leadership.
2. Human Capital.
3. Executive Leadership.
4. School Culture.
5. Strategic Operations.

Include all applicable indicators and performance descriptors.

Support:

* Principal self-assessment.
* Professional growth goals.
* Student growth goals.
* Beginning-of-year conferences.
* Leadership visits and evidence collection.
* Midyear reviews.
* End-of-year conferences.
* Summative ratings.
* Goal attainment.
* Principal reflections.
* Leadership development planning.

The application must accommodate the T-PESS goal-setting process, including the distinction between the principal’s individual professional growth and campus student growth goals.

D. Assistant principals and other campus administrators

Provide a dedicated administrator framework configuration.

Support 19 TAC §150.1028.

Allow districts to:

* Evaluate assistant principals.
* Adapt T-PESS where authorized and appropriate.
* Create local administrator frameworks.
* Associate criteria with job descriptions.
* Establish different evaluation schedules and requirements where permitted.

Do not automatically apply every principal criterion to an assistant principal.

E. Local appraisal systems

Support district and campus-approved local teacher and principal appraisal systems.

This must be more sophisticated than uploading a rubric.

Include a governance workflow that documents applicable requirements for:

* District planning and decision-making committees.
* Campus planning and decision-making committees.
* Consultation.
* Appraisal criteria.
* Superintendent recommendations.
* Board approval.
* Adopted policies and procedures.
* Effective dates.
* Applicable submissions and supporting documentation.

For local teacher appraisal systems, account for the applicable statutory requirements concerning discipline management practices, individual student academic progress, observable job-related criteria, and required appraisal processes.

Do not allow users to activate an alternative framework simply by selecting a different dropdown option.

Require appropriate governance documentation and authorized approval.

F. Other employee frameworks

Create configurable evaluation types for:

* Counselors.
* Librarians.
* Nurses.
* Instructional coaches.
* District instructional administrators.
* Central office administrators.
* Other employee groups.

These frameworks must not be mislabeled as T-TESS or T-PESS.

6. INSTRUCTIONAL ALIGNMENT ENGINE

This is one of the most important additions.

Elevate must connect employee performance and professional development to district instructional priorities.

Create a District Instructional Framework area.

Allow administrators to configure:

* District instructional model.
* Instructional priorities.
* Curriculum expectations.
* TEKS alignment.
* District-adopted instructional materials.
* High-quality instructional materials.
* Student engagement priorities.
* Instructional rigor.
* Differentiation expectations.
* Assessment practices.
* PLC expectations.
* Campus improvement priorities.
* District strategic goals.

Allow the district to associate selected instructional resources with appropriate evaluation dimensions.

An evaluator should be able to understand how observed instructional practices connect with established district expectations.

IMPORTANT:

District instructional priorities must not automatically become additional appraisal criteria.

Only approved and applicable appraisal criteria may determine formal ratings.

The instructional alignment engine provides professional context and development opportunities without creating unauthorized evaluation standards.

7. STUDENT GROWTH AND LEARNING INTELLIGENCE

Build a dedicated student growth workspace.

Do not confuse student achievement with student growth.

Support district-selected growth measures appropriate to the educator’s assignment and local appraisal framework.

Capabilities:

* Baseline performance.
* Expected growth.
* Actual growth.
* Assessment windows.
* Growth measures.
* Student rosters.
* Course and section associations.
* Student assignment history.
* Teacher attribution.
* Appropriate pre- and post-assessment data.
* Growth progress.
* Documentation.
* Reflection.
* Final analysis.

Allow districts to select appropriate measures for different subjects, grade levels, and educator roles.

Support assessment integrations where available.

Provide student growth reporting without requiring every teacher to use STAAR as the only measure.

Account for:

* Student mobility.
* Enrollment timing.
* Teacher-of-record changes.
* Shared instructional responsibility.
* Course changes.
* Missing data.
* Assessment validity.
* Small student populations.
* Applicable special population considerations.

Allow authorized district leaders to establish local rules concerning inclusion, exclusions, attribution, and data quality.

Every growth measure must document its methodology and source.

Never equate a single test result with teaching effectiveness.

Never allow AI to calculate an educator’s final appraisal rating based on raw student performance data.

8. FORMATIVE COACHING AND FORMAL APPRAISAL

Create two connected but distinguishable environments.

A. Formative instructional coaching

Support:

* Classroom walkthroughs.
* Informal visits.
* Coaching conversations.
* Instructional feedback.
* Reflection.
* Professional learning follow-up.
* Campus instructional trends.

The system should make these activities fast and simple.

B. Formal appraisal

Support:

* Required observations.
* Applicable conferences.
* Official appraisal evidence.
* Performance ratings.
* Teacher responses.
* Required documentation.
* Final reports.
* Appeals where applicable.

Allow districts to define whether and how formative records may be considered in a formal appraisal.

Never automatically transfer every walkthrough into an official appraisal rating.

Clearly identify the purpose, status, permissions, and retention classification of each record.

Ensure the district can apply its adopted policy and applicable records requirements.

9. OBSERVATION AND EVIDENCE INTELLIGENCE

Build an excellent observation workspace.

The evaluator must be able to enter a classroom and document meaningful observations without struggling with the interface.

Capabilities:

* Mobile-first design.
* Quick note entry.
* Voice-to-text integration where authorized.
* Timestamped evidence.
* Classroom observation templates.
* Rubric selection.
* Dimension references.
* Student learning evidence.
* Attachment support.
* Follow-up questions.
* Conference notes.
* Autosave.
* Draft recovery.
* Version history.

An observation record must distinguish:

* Direct observation.
* Teacher-provided evidence.
* Student work.
* Assessment data.
* Conference information.
* Other supporting documentation.

Every evidence item must preserve:

* Source.
* Author.
* Date.
* Context.
* Related evaluation.
* Associated criteria.
* Permissions.
* Revision history.

Build an intelligent evidence navigator.

An evaluator should be able to open a rubric dimension and immediately find relevant evidence collected throughout the evaluation year.

Allow evidence to support multiple dimensions when justified without duplicating the original record.

AI may suggest relevant rubric references but must not independently determine that evidence satisfies a performance descriptor.

10. FEEDBACK QUALITY ENGINE

This needs to be a significant differentiator.

The application should help evaluators provide feedback that is:

* Specific.
* Evidence-based.
* Timely.
* Actionable.
* Understandable.
* Connected to professional practice.
* Appropriate to the educator’s role.

Create guided feedback tools that distinguish:

1. What was observed.
2. What the evidence demonstrates.
3. Why it matters.
4. What is working well.
5. What could be improved.
6. What action or support is appropriate.
7. How progress will be reviewed.

Allow teachers to respond and reflect.

Build an optional feedback quality checker that identifies generic language, missing evidence references, unclear recommendations, or unsupported conclusions.

Do not let AI manufacture instructional evidence or determine a final rating.

11. PROFESSIONAL GROWTH AND DEVELOPMENT ENGINE

Create an integrated professional growth environment.

Support:

* Professional growth goals.
* Student growth goals.
* Coaching plans.
* Mentoring.
* Professional learning.
* Instructional resources.
* Workshops.
* Conferences.
* Online learning.
* PLC participation.
* Development plans.
* Progress monitoring.

Create a searchable resource library.

Each resource should have:

* Title.
* Description.
* Owner.
* Source.
* Applicable roles.
* Relevant framework dimensions.
* Instructional alignment.
* Resource type.
* Publication date.
* Review date.
* Accessibility information.
* Licensing or usage restrictions.

Build a connection between evaluation findings and relevant learning opportunities.

Allow employees to create personal development plans and monitor progress.

Support district-provided development resources and external resources.

Do not use professional development attendance alone as proof of improved instructional performance.

12. PRINCIPAL AND SCHOOL LEADERSHIP INTELLIGENCE

Create a separate principal workspace.

Principals should be able to manage teacher evaluations while participating in their own T-PESS or applicable leadership evaluation.

Support the dual role without confusion.

The principal dashboard should include:

* Assigned teacher evaluations.
* Observation schedule.
* Outstanding feedback.
* Overdue responsibilities.
* Teacher development goals.
* Campus instructional trends.
* Coaching activity.
* Professional learning needs.
* Evaluation completion.
* Principal self-assessment.
* Leadership growth goals.
* Student growth goals.
* Appraiser feedback.
* Leadership evaluation progress.

Allow the principal to connect their leadership development goals to campus instructional improvement priorities.

Build principal-specific reporting that helps district administrators support campus leadership without reducing campus quality to a single rating.

13. CHIEF ACADEMIC OFFICER / CHIEF SCHOOLS OFFICER DASHBOARD

This is a critical executive capability.

Create a district-level instructional effectiveness dashboard.

The CAO or CSO should be able to understand district-wide development patterns and identify where additional support may be beneficial.

Include:

* Evaluation completion.
* Observation activity.
* Feedback timeliness.
* Feedback quality indicators.
* Professional growth progress.
* Campus instructional trends.
* Rubric dimension trends.
* Professional learning needs.
* Campus leadership development.
* Student growth measure completion.
* Evaluator calibration trends.
* Evaluation process bottlenecks.

Provide analysis by:

* School.
* Grade level.
* Subject.
* Employee role.
* Framework.
* Evaluation dimension.
* Evaluation cycle.
* Instructional priority.

Show meaningful longitudinal trends.

Use appropriate aggregation and minimum-group thresholds to protect privacy.

Do not produce simplistic teacher rankings or campus leaderboards.

Do not use raw performance ratings as a substitute for instructional context.

Make it possible to distinguish:

* District-wide development opportunities.
* Campus-specific needs.
* Individual growth needs.
* Training and support gaps.
* Potential process inconsistencies.

Provide drill-down functionality subject to user permissions.

The dashboard should help answer:

* Where are our greatest instructional strengths?
* Where should we invest in professional development?
* Are evaluators providing useful and timely feedback?
* Are campus leaders developing their instructional leadership capacity?
* Are teachers receiving appropriate support?
* Are evaluation practices consistent across campuses?
* Are our instructional priorities reflected in professional learning?

14. EVALUATOR COMMAND CENTER

Build an operational dashboard for evaluators.

Show:

* Assigned employees.
* Evaluation stage.
* Upcoming observations.
* Upcoming conferences.
* Incomplete documentation.
* Deadlines.
* Overdue activities.
* Pending responses.
* Required approvals.
* Employee acknowledgment.
* Workload distribution.

Prioritize actions by urgency.

Every metric must be clickable.

Allow evaluators to switch between calendar, list, employee, and campus views.

Include a persistent quick-action menu.

15. EMPLOYEE EXPERIENCE

Build a separate, polished employee dashboard.

Show:

* My evaluation.
* My evaluator.
* Evaluation framework and version.
* Current status.
* Required activities.
* Upcoming dates.
* My goals.
* My evidence.
* Observation feedback.
* Conference information.
* Professional learning.
* Self-assessments.
* Historical evaluations.
* Final reports.
* Employee responses.

Employees should always know:

* What is expected of them.
* What they have completed.
* What remains outstanding.
* What feedback they have received.
* What opportunities are available to support their growth.

Make the system supportive, clear, and transparent.

16. TEACHER INCENTIVE ALLOTMENT

Create a separate TIA Intelligence component.

Support applicable current requirements, including:

* Acknowledged.
* Recognized.
* Exemplary.
* Master.
* National Board-related designation pathways.
* Observation measures.
* Student growth measures.
* Local designation criteria.
* Eligibility.
* Designation tracking.
* Validation documentation.
* Data quality.
* Applicable submissions.
* Historical records.
* Compensation-planning support.

Support applicable statistical validation, correlation analysis, and inter-rater reliability.

Allow administrators to configure applicable TIA standards with effective dates and source references.

Distinguish between the appraisal framework, district-approved local designation system, and applicable state performance standards.

Do not assume all districts participate in TIA.

Do not assume every appraisal automatically produces a TIA designation.

Do not hardcode funding amounts or historical designation thresholds.

Do not automatically predict or award designations.

Provide a controlled data connection between Elevate evaluation records and TIA records.

17. NOTIFICATION AND WORKFLOW CENTER

Create a fully configurable notification system.

Channels:

* In-app.
* Email.
* Optional SMS.
* Optional push notifications.

Support:

* Assignment notifications.
* Observation reminders.
* Conference reminders.
* Goal-setting deadlines.
* Required document reminders.
* Feedback notifications.
* Employee response reminders.
* Summative report notifications.
* Overdue alerts.
* Escalation rules.
* Daily and weekly summaries.

Allow district administrators to establish defaults and mandatory alerts.

Allow users to configure permitted individual preferences.

Provide notification history, delivery status, and failure monitoring.

Eliminate repetitive and unnecessary notifications.

18. CALIBRATION AND EVALUATOR DEVELOPMENT

Build a robust calibration center.

Include:

* Training scenarios.
* Example observations.
* Sample evidence.
* Authorized expert-scored examples.
* Rubric interpretation.
* Scoring exercises.
* Evaluator practice.
* Inter-rater agreement analysis.
* Certification records.
* Refresher training.
* Calibration history.

Build an evaluator development dashboard.

Help identify where additional training may improve consistency.

Use statistical information as a starting point for professional development and review, not as automatic evidence of bias or misconduct.

19. RESOURCE AND KNOWLEDGE CENTER

This needs to be more than a collection of static documents.

Create an integrated resource library containing:

* T-TESS resources.
* T-TESS 2 resources.
* T-PESS resources.
* Rubric guides.
* Observation examples.
* Instructional strategies.
* District instructional expectations.
* Coaching resources.
* Professional development materials.
* Conference guides.
* Employee handbooks and applicable procedures.
* Frequently asked questions.
* Training videos.
* Job aids.

Include:

* Full-text search.
* Tags.
* Filters.
* Role-based recommendations.
* Related framework dimensions.
* Favorites.
* Recently viewed resources.
* Version history.

Provide contextual help from within observation, rubric, feedback, and conference screens.

20. REPORTING AND BUSINESS INTELLIGENCE

Create professional reporting capabilities.

Reports should include:

* Individual evaluation reports.
* Teacher development reports.
* Principal evaluation reports.
* Campus reports.
* District summary reports.
* Evaluation completion.
* Observation activity.
* Feedback quality.
* Professional development.
* Goal attainment.
* Student growth measure status.
* TIA data.
* Evaluator calibration.
* Historical trends.

Support PDF, Excel, and CSV exports.

Allow configurable templates.

Preserve exact framework and rule versions used in every report.

Distinguish official appraisal results from internal formative coaching analytics.

Provide appropriate access and export restrictions.

21. AI INTEGRATION AND PROVIDER SETTINGS

AI must be optional and provider-independent.

Create secure AI configuration settings.

Support compatible providers such as:

* OpenAI.
* Anthropic.
* Google Gemini.
* District-hosted LLMs.
* Local model endpoints.
* Future providers.

Allow authorized administrators to configure:

* Provider.
* Model.
* API credentials.
* Connection testing.
* Feature permissions.
* Model availability.
* Usage limits.
* Cost limits.
* Retention settings.
* External data processing permissions.

All API credentials must be handled server-side using secure secret management.

Never expose credentials in frontend code, browser storage, or application logs.

Provide a district-wide option to disable external AI.

Potential AI functions:

1. Observation note organization.
2. Evidence categorization.
3. Rubric reference suggestions.
4. Instructional feedback drafting.
5. Conference question development.
6. Professional learning recommendations.
7. Report drafting.
8. Resource search.
9. Historical trend summaries.
10. Administrative workflow assistance.
11. Document summarization.
12. Instructional priority analysis.

AI must not:

* Independently assign appraisal scores.
* Independently issue final performance ratings.
* Make employment decisions.
* Invent observations or evidence.
* Infer student characteristics unnecessarily.
* Make unsupported claims about teacher effectiveness.
* Replace an appraiser’s judgment.

Clearly label AI-generated content.

Require evaluator review and approval.

Retain appropriate AI activity audit records.

22. USER INTERFACE AND EXPERIENCE DESIGN

Create a premium enterprise education application.

Avoid generic administrative dashboard layouts.

The design should feel like a modern professional platform used daily by school leaders.

Design principles:

* Excellent visual hierarchy.
* High usability.
* Strong typography.
* Consistent spacing.
* Intuitive workflows.
* Searchable content.
* Minimal clicks.
* Contextual support.
* Responsive layouts.
* Accessible color contrast.
* WCAG 2.2 AA design goal.
* Keyboard accessibility.
* Professional charts and visualizations.

Create a comprehensive design system.

Include:

* Color tokens.
* Typography.
* Spacing.
* Navigation.
* Cards.
* Tables.
* Forms.
* Search.
* Filters.
* Modals.
* Notifications.
* Calendars.
* Rubric displays.
* Observation workspaces.
* Progress indicators.
* Charts.

Create distinct interfaces for:

* Teacher.
* Principal.
* Assistant principal.
* Evaluator.
* District administrator.
* Chief Academic Officer.
* Chief Schools Officer.
* HR and evaluation administration.

Do not expose unnecessary administrative features to teachers.

Do not force district administrators through teacher-oriented navigation.

Every screen should have a clear purpose.

23. DATA ARCHITECTURE

Inspect the existing K12 Stack architecture before designing or modifying the database.

Use existing authentication, permissions, navigation, and common services wherever appropriate.

Avoid redundant modules.

Core data entities should include:

* Districts.
* Users.
* Employees.
* Employee assignments.
* Positions.
* Campuses.
* Departments.
* Evaluators.
* Appraiser authorizations.
* Evaluation cycles.
* Frameworks.
* Framework versions.
* Domains.
* Dimensions.
* Indicators.
* Performance levels.
* Evaluation assignments.
* Observations.
* Walkthroughs.
* Evidence.
* Artifacts.
* Goals.
* Conferences.
* Ratings.
* Feedback.
* Professional development.
* Resources.
* Growth measures.
* Assessment data references.
* Reports.
* Acknowledgments.
* Appeals and amendments where applicable.
* Notifications.
* Calibration records.
* TIA records.
* AI settings.
* Audit events.

Maintain relational integrity and effective dating.

Preserve historical records.

Keep framework configuration separate from evaluation transactions.

A framework update must never silently modify completed evaluations.

24. SECURITY, RECORDS AND PRIVACY

Implement:

* Tenant isolation.
* Role-based access.
* Row-level authorization where appropriate.
* Secure authentication.
* SSO.
* MFA support.
* Encryption in transit.
* Encryption at rest.
* Audit trails.
* Secure evidence storage.
* Access monitoring.
* Records retention configuration.
* Legal hold support.
* Controlled exports.
* Data backup.
* Recovery testing.

Apply FERPA-conscious design and appropriate district privacy requirements.

Separate student data from employee evaluation data wherever possible, using controlled references when needed.

Never assume all evaluation records are universally confidential or universally public.

Allow districts to configure records processes in accordance with applicable law and adopted policies.

AI processing must follow district-approved data-sharing controls.

25. TECHNICAL IMPLEMENTATION

Inspect the current repository and K12 Stack technology stack before selecting implementation patterns.

Do not unnecessarily replace working technology.

Build modular components.

Preserve existing functionality.

Create reusable services.

Document APIs.

Use migrations.

Create automated tests.

Implement realistic sample data only in clearly identified demonstration environments.

Never display fabricated production analytics.

Ensure every visible control has an actual functioning purpose.

26. DEVELOPMENT PHASES

PHASE 1: ARCHITECTURE AND RESEARCH

Inspect the repository.

Identify architecture, database, roles, authentication, existing modules, integrations, and design conventions.

Complete competitive research and regulatory analysis.

Produce an architecture plan and requirements traceability matrix.

PHASE 2: USER EXPERIENCE AND DESIGN

Design user journeys for each role.

Create the design system.

Develop high-fidelity prototypes of:

* Evaluator dashboard.
* Teacher dashboard.
* Principal dashboard.
* District administration.
* CAO/CSO dashboard.
* Observation workspace.
* Evidence navigator.
* Framework administration.
* Professional growth.
* Notification settings.

Review these experiences from the perspective of actual educators and school leaders.

PHASE 3: CORE APPLICATION

Implement:

* Framework Engine.
* Evaluation cycles.
* Employee assignments.
* User permissions.
* Evaluator Command Center.
* Employee experience.
* Observation and evidence.
* Conferences.
* Feedback.
* Reports.

PHASE 4: ACADEMIC INTELLIGENCE

Implement:

* Instructional alignment.
* Student growth.
* Professional development.
* Principal leadership development.
* Campus instructional trends.
* Executive dashboards.

PHASE 5: TEXAS SPECIALIZATION

Implement:

* T-TESS.
* T-TESS 2.
* T-PESS.
* Assistant principal evaluation.
* Local appraisal frameworks.
* Appraiser qualifications.
* Texas regulatory controls.
* TIA integration.

PHASE 6: ADVANCED CAPABILITIES

Implement:

* Calibration.
* AI integration.
* Resource intelligence.
* Advanced analytics.
* Notification automation.
* External integrations.

PHASE 7: VALIDATION

Test actual user workflows.

Use test scenarios involving:

* A first-year teacher.
* A veteran teacher.
* A special education teacher.
* An elementary principal.
* A high school principal.
* An assistant principal.
* An evaluator with 30 assigned teachers.
* A district administrator.
* A Chief Academic Officer.
* A district changing from T-TESS to T-TESS 2.

Verify each person’s access and experience.

Test framework integrity, student growth calculations, records preservation, notification behavior, and security.

27. ACCEPTANCE CRITERIA

The application is not finished merely because pages render.

The product must demonstrate:

1. A fully functional evaluation cycle.
2. Distinct employee, evaluator, principal, and district experiences.
3. A configurable framework engine.
4. Correct framework version preservation.
5. Functional observations and evidence.
6. Effective feedback workflows.
7. Student growth measure management.
8. Professional growth planning.
9. District instructional alignment.
10. Executive-level academic dashboards.
11. Texas evaluation framework support.
12. Notification configuration.
13. Working report generation.
14. Auditability.
15. Correct permission enforcement.
16. Functional AI configuration.
17. Human-controlled appraisal decisions.
18. Responsive mobile experience.
19. Automated tests.
20. Deployment and administration documentation.

28. SUCCESS METRICS

Evaluate the product based on educational value and operational efficiency.

Operational measures:

* Evaluation completion.
* Time spent on administrative tasks.
* Duplicate entry reduction.
* Notification effectiveness.
* Report preparation time.
* Evaluator workload.

Instructional measures:

* Feedback timeliness.
* Feedback specificity.
* Professional growth progress.
* Evaluator calibration.
* Completion of development plans.
* Goal attainment.
* Alignment between development opportunities and identified needs.

Organizational measures:

* Teacher usability feedback.
* Principal usability feedback.
* District adoption.
* Campus consistency.
* Resource utilization.
* System reliability.

Do not claim improvements in student achievement solely because evaluation completion or professional development participation increased.

Measure educational outcomes separately and interpret them in context.

29. FINAL PRODUCT EXPECTATION

Deliver a complete, professionally designed and functional K12 Stack Elevate application.

It must be more than an eVAL replacement.

It must be an integrated educator effectiveness and instructional growth platform.

A teacher should find it transparent and useful.

A principal should find it efficient and supportive of instructional leadership.

An evaluator should find it reliable and easy to manage.

A Chief Academic Officer should find the data valuable for improving instructional practice and directing professional learning.

A superintendent should find it useful for strengthening the district’s educational strategy.

A district technology department should find it secure, maintainable, and affordable.

A district finance department should recognize the value of owning the platform rather than paying recurring commercial subscription fees.

Build it so that K12 Stack owns the technology, the district controls its data and configuration, and educational resources can be redirected toward students and teachers.

Do not stop at a concept or static demonstration.

Inspect, architect, design, implement, test, and deliver working functionality.

Make sound assumptions when details are missing. Document important architectural and regulatory decisions. Do not invent legal requirements or build unverified assumptions into production workflows.

The goal is to create the next generation of educator evaluation and professional growth software.