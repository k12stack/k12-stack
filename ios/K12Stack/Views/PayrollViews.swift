import K12StackCore
import SwiftUI

// Payroll on the phone (Payroll 0272): the website's Payroll, Pay runs and Payroll setup screens, to read. Payroll is
// Business and Finance, so its steps are taken on the website; the phone shows where each run stands and who is on
// first. The server decides who sees any of it.

/// One of the website's screens, opened natively from the person's Stacks list.
struct AreaScreenView: View {
    let screen: AppArea.Screen

    var body: some View {
        switch (screen.stack, screen.screen) {
        case ("business_office", "Payroll"): PayrollHomeView()
        case ("business_office", "Pay runs"): PayRunsView()
        case ("business_office", "Payroll setup"): PayrollSetupView()
        case ("work_orders", "Cleanliness"): CleanlinessView()
        case ("safety", "Today"): SafetyTodayView()
        case ("safety", "Doors"): SafetyDoorsView(campus: nil)
        case ("safety", "Report a problem"): SafetyReportProblemView()
        case (_, "Settings"): StackSettingsView(stack: screen.stack, title: screen.title)
        case (_, "Import"): BulkImportView(stack: screen.stack)
        case (_, "Signatures"): SignaturesView()
        case ("safety", "Setup"): SafetySetupView()
        case ("facility_rentals", "Game tickets"): GameTicketsView()
        case ("work_orders", "Overview"): MaintenanceOverviewView()
        case ("work_orders", "Assets and PM"): MaintenanceAssetsView()
        case ("work_orders", "Inspections"): MaintenanceInspectionsView()
        case ("work_orders", "Campus health"): MaintenanceCampusHealthView()
        case ("work_orders", "Parts"): MaintenancePartsView()
        case ("work_orders", "Asbestos and pests"): BuildingRegistersView()
        case ("facility_rentals", "Overview"): RentalsOverviewView()
        case ("facility_rentals", "Requests"): RentalsRequestsView()
        case ("facility_rentals", "Calendar"): RentalsCalendarView()
        case ("facility_rentals", "Payments"): RentalsPaymentsView()
        case ("facility_rentals", "Organizations"): RentalsOrganizationsView()
        case ("facility_rentals", "Venues"): RentalsVenuesView()
        case ("facility_rentals", "Blackouts"): RentalsBlackoutsView()
        case ("facility_rentals", "Book a venue"): RentalsBookVenueView()
        case ("facility_rentals", "My bookings"): RentalsMyBookingsView()
        case ("projects", "Overview"): CapitalOverviewView()
        case ("projects", "Projects"): CapitalProjectsView()
        case ("projects", "Change orders"): CapitalChangeOrdersView()
        case ("projects", "Pay applications"): CapitalPayAppsView()
        case ("projects", "RFIs and submittals"): CapitalRFIsView()
        case ("projects", "Board report"): CapitalBoardReportView()
        case ("projects", "Funding"): CapitalFundingView()
        case ("energy", "Command center"): EnergyCommandCenterView()
        case ("energy", "Equipment"): EnergyEquipmentView()
        case ("energy", "Accounts and meters"): EnergyAccountsView()
        case ("energy", "Bills"): EnergyBillsView()
        case ("energy", "Budget and forecast"): EnergyBudgetView()
        case ("transportation", "Overview"): TransportationOverviewView()
        case ("transportation", "Riders"): TransportationRidersView()
        case ("transportation", "Stops and routes"): TransportationStopsRoutesView()
        case ("transportation", "Map"): TransportationMapView()
        case ("transportation", "Drivers"): TransportationDriversView()
        case ("transportation", "Fleet"): TransportationFleetView()
        case ("transportation", "Trips"): TransportationTripsView()
        case ("transportation", "Special transportation"): TransportationSpecialView()
        case ("transportation", "Incidents"): TransportationIncidentsView()
        case ("transportation", "What the rules ask"): TransportationRulesView()
        case ("safety", "Calendar"): SafetyCalendarView()
        case ("safety", "Drills"): SafetyDrillsView()
        case ("safety", "Plans"): SafetyPlansView()
        case ("safety", "Committee"): SafetyCommitteeView()
        case ("safety", "Audits and findings"): SafetyAuditsView()
        case ("safety", "People"): SafetyPeopleView()
        case ("safety", "Equipment"): SafetyEquipmentView()
        case ("safety", "Threat teams"): SafetyThreatTeamsView()
        case ("safety", "Events"): SafetyEventsView()
        case ("safety", "Incidents"): SafetyIncidentsView()
        case ("safety", "Evidence"): SafetyEvidenceView()
        case ("safety", "What the rules ask"): SafetyRulesView()
        case ("work_orders", "Give out work"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("work_orders", "Calendar"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("work_orders", "Procedures"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("work_orders", "Checklists"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("technology", "Loaners"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("technology", "Ticket rules"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("technology", "Procedures"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Overview"): HROverviewView()
        case ("hr", "People"): HRPeopleView()
        case ("hr", "Positions"): HRPositionsView()
        case ("hr", "Hiring"): HRHiringView()
        case ("hr", "Credentials"): HRCredentialsView()
        case ("hr", "Staff courses"): HRStaffCoursesView()
        case ("hr", "Clearances"): HRClearancesView()
        case ("hr", "Calendars"): HRCalendarsView()
        case ("hr", "Pay rates"): HRPayRatesView()
        case ("hr", "Leave"): HRLeaveView()
        case ("hr", "Substitutes"): HRSubstitutesView()
        case ("hr", "Time"): HRTimeView()
        case ("hr", "Jobs and shifts"): TimeJobsView()
        case ("hr", "Kiosk"): TimeKioskView()
        case ("hr", "Relations"): HRRelationsView()
        case ("hr", "Onboarding"): HROnboardingView()
        case ("hr", "My HR"): HRMyHRView()
        case ("hr", "Jobs"): HRJobsView()
        case ("hr", "My hiring"): HRMyHiringView()
        case ("hr", "Hiring desk"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Job descriptions"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "New hires"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "I-9 forms"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Personnel files"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Contracts"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Pay plans"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Raise options"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Benefits"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Health coverage forms"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Service records"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("hr", "Required training"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("campus", "My day"): CampusMyDayView()
        case ("campus", "My requests"): MyRequestsView()
        case ("campus", "My HR"): CampusMyHRView()
        // My job and Staffing (0575), and Human Resource's five below: described once by the server for the website and the phone
        case ("campus", "My papers"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("campus", "My job"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("campus", "Shop"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Price lists"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Vendor sign-ins"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("campus", "My benefits"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("campus", "Training"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("campus", "Staffing"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("campus", "My courses"): CampusMyCoursesView()
        case ("campus", "My team"): TimeTeamView()
        case ("campus", "Absences"): CampusAbsencesView()
        case ("campus", "My tickets"): MyTicketsView()
        case ("campus", "How-to guides"): GuidesView()
        case ("campus", "Directory"): DirectoryView()
        case ("campus", "Forms"): FormsView()
        case ("technology", "Links"): SystemLinksView()
        case ("campus", "Subs"): CampusSubsView()
        case ("campus", "Staff"): CampusStaffView()
        case ("campus", "Access"): CampusAccessView()
        case ("campus", "Sub jobs"): CampusSubJobsView()
        case ("campus", "My schedule"): CampusMyScheduleView()
        case ("campus", "My profile"): CampusMyProfileView()
        // The Board stack answers these for every employee: adopted policy, a grievance to hear, a legal hold (0362 to 0364)
        case ("campus", "District policies"): GovernanceScreenView(stack: "governance", screen: screen.screen, title: screen.title)
        case ("campus", "Grievances"): GovernanceScreenView(stack: "governance", screen: screen.screen, title: screen.title)
        case ("campus", "Legal holds"): GovernanceScreenView(stack: "governance", screen: screen.screen, title: screen.title)
        case ("elevate", "Overview"): ElevateOverviewView()
        case ("elevate", "Command center"): ElevateCommandCenterView()
        case ("elevate", "Visits"): ElevateVisitsView()
        case ("elevate", "Calendar"): ElevateCalendarView()
        case ("elevate", "Growth plan"): ElevateGrowthPlanView()
        case ("elevate", "Resources"): ElevateResourcesView()
        case ("elevate", "Student growth"): ElevateStudentGrowthView()
        case ("elevate", "Calibration"): ElevateCalibrationView()
        case ("elevate", "Instruction"): ElevateInstructionView()
        case ("elevate", "Frameworks"): ElevateFrameworksView()
        case ("elevate", "Walkthrough forms"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("elevate", "Assignments"): ElevateAssignmentsView()
        case ("elevate", "Incentive allotment"): ElevateIncentiveView()
        case ("elevate", "Reports"): ElevateReportsView()
        case ("elevate", "Rules"): ElevateRulesView()
        case ("learning", "My classes"): LearningMyClassesView()
        case ("learning", "Course pages"): LearningCoursePagesView()
        case ("learning", "Gradebook"): LearningGradebookView()
        case ("learning", "Grade work"): LearningGradeWorkView()
        case ("learning", "Quizzes"): LearningQuizzesView()
        case ("learning", "Rubrics"): LearningRubricsView()
        case ("learning", "Grading alerts"): LearningGradingAlertsView()
        case ("learning", "Progress notices"): LearningProgressNoticesView()
        case ("learning", "Library"): LearningLibraryView()
        case ("learning", "Campus"): LearningCampusView()
        case ("learning", "Notice tracker"): LearningNoticeTrackerView()
        case ("learning", "Eligibility"): LearningEligibilityView()
        case ("learning", "TEKS coverage"): LearningCoverageView()
        case ("learning", "Material reviews"): LearningMaterialReviewsView()
        case ("learning", "Class tools"): LearningClassToolsView()
        case ("learning", "Rosters"): LearningRostersView()
        case ("learning", "Connections"): LearningConnectionsView()
        case ("learning", "TEKS"): LearningTeksView()
        case ("learning", "Courses"): LearningCoursesView()
        case ("student_records", "Students"): StudentRecordsStudentsView()
        case ("student_records", "Families"): StudentRecordsFamiliesView()
        case ("student_records", "Enrollment"): StudentRecordsEnrollmentView()
        case ("student_records", "Transfers"): StudentRecordsTransfersView()
        case ("student_records", "Next year"): StudentRecordsNextYearView()
        case ("student_records", "Compare"): StudentRecordsCompareView()
        case ("student_records", "Attendance"): StudentRecordsAttendanceView()
        case ("student_records", "Scheduling"): StudentRecordsSchedulingView()
        case ("student_records", "Report cards"): StudentRecordsReportCardsView()
        case ("student_records", "Discipline"): StudentRecordsDisciplineView()
        case ("student_records", "Special programs"): StudentRecordsSpecialProgramsView()
        case ("student_records", "Athletics"): StudentRecordsAthleticsView()
        case ("student_records", "Check-out"): CheckoutView()
        case ("student_records", "Data protection"): StudentRecordsDataProtectionView()
        case ("planning_funding", "Overview"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Plans"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Funding"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Progress"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Reviews"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Committees"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "What the law asks"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Compliance"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Grants"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Evidence"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Requirement library"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("planning_funding", "Priorities"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Overview"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Requests"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Discovery"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Review"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Release"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Department work"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Legal"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("public_information", "Connectors"): PPScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("technology", "Overview"): TechnologyOverviewView()
        case ("technology", "Equipment"): TechnologyEquipmentView()
        case ("technology", "Check-out"): CheckoutView()
        case ("technology", "Supplies"): TechnologySuppliesView()
        case ("technology", "Replacement plan"): TechnologyReplacementView()
        case ("technology", "Purchasing"): TechnologyPurchasingView()
        case ("technology", "Network"): TechnologyNetworkView()
        case ("technology", "Cybersecurity"): TechnologyCyberView()
        case ("technology", "Team"): TechnologyTeamView()
        case ("technology", "Automations"): TechnologyAutomationsView()
        case ("business_office", "Overview"): BusinessScreenView(screen: screen)
        case ("business_office", "Budget"): BusinessScreenView(screen: screen)
        case ("business_office", "Next year's budget"): BusinessScreenView(screen: screen)
        case ("business_office", "Chart of accounts"): BusinessScreenView(screen: screen)
        case ("business_office", "Requisitions"): BusinessScreenView(screen: screen)
        case ("business_office", "Purchase orders"): BusinessScreenView(screen: screen)
        case ("business_office", "Contracts"): BusinessScreenView(screen: screen)
        case ("business_office", "Contract review"): BusinessScreenView(screen: screen)
        case ("business_office", "Procurements"): BusinessScreenView(screen: screen)
        case ("business_office", "Vendors"): BusinessScreenView(screen: screen)
        case ("business_office", "Inventory"): BusinessScreenView(screen: screen)
        case ("business_office", "Cards and travel"): BusinessScreenView(screen: screen)
        case ("business_office", "Payments by year"): BusinessScreenView(screen: screen)
        case ("business_office", "General ledger"): BusinessScreenView(screen: screen)
        case ("business_office", "Financial statements"): BusinessScreenView(screen: screen)
        case ("business_office", "Year end"): BusinessScreenView(screen: screen)
        case ("business_office", "Receipts"): BusinessScreenView(screen: screen)
        case ("business_office", "Receivables"): BusinessScreenView(screen: screen)
        case ("business_office", "Activity funds"): BusinessScreenView(screen: screen)
        case ("business_office", "Investments"): BusinessScreenView(screen: screen)
        case ("business_office", "Grants"): BusinessScreenView(screen: screen)
        case ("business_office", "Capital assets"): BusinessScreenView(screen: screen)
        case ("business_office", "Leases"): BusinessScreenView(screen: screen)
        case ("business_office", "Debt"): BusinessScreenView(screen: screen)
        case ("business_office", "Working papers"): BusinessScreenView(screen: screen)
        case ("business_office", "Board report"): BusinessScreenView(screen: screen)
        case ("business_office", "Bank accounts"): BusinessScreenView(screen: screen)
        case ("business_office", "Bank reconciliation"): BusinessScreenView(screen: screen)
        case ("business_office", "Old checks"): BusinessScreenView(screen: screen)
        case ("business_office", "Switching over"): BusinessScreenView(screen: screen)
        case ("business_office", "Reports"): BusinessScreenView(screen: screen)
        case ("business_office", "Bank and tax files"): BusinessScreenView(screen: screen)
        // Core's lists, for the superintendent and the System Architects (0375)
        case ("core", "Org chart"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("core", "Job titles"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("core", "Approval paths"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("core", "Connections"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("core", "Stacks"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("core", "Outside tools"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Budget book"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Monthly picture"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Forecast"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Cash flow"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Similar districts"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Sealed bids"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Positions to fund"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("business_office", "Benefit deductions"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Daily reports"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Site items"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Drawings"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Site meetings"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Materials"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Contractors"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Schedule"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Closeout"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Project cash"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Capital plan"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("projects", "Facility plan"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("student_records", "Enrollment outlook"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("student_records", "Attendance areas"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("student_records", "School events"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("student_records", "Fees and lunch"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("learning", "Family messages"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("learning", "District tests"): LENoticeGate(title: screen.title) { GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title) }
        case ("learning", "Master courses"): LENoticeGate(title: screen.title) { GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title) }
        case ("learning", "Easy for everyone"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("learning", "Falling behind"): LENoticeGate(title: screen.title) { GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title) }
        case ("learning", "Class lists and grades"): LENoticeGate(title: screen.title) { GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title) }
        case ("learning", "Picture sign-in"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("learning", "Class notices"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("learning", "Outside tools"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("learning", "Live class"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Command center"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Workspace"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Meeting briefing"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Agendas"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Meetings"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Directives"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Policies"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Recordings"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Closed sessions"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Closed papers"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Grievances"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Records"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Legal holds"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Limits to confirm"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Packets"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Trustee questions"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Training"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Public page"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Law changes"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Policy audit"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("governance", "Calendar"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("communications", "Overview"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("communications", "Compose"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("communications", "Messages"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("communications", "Alerts"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        case ("communications", "Audiences"): GovernanceScreenView(stack: screen.stack, screen: screen.screen, title: screen.title)
        default:
            ContentUnavailableView(screen.title, systemImage: screen.symbol,
                                   description: Text("This screen comes with the next update of the app."))
        }
    }
}

/// The stacks the person can open, nested so a chief's long list takes one line (Thomas, 2026-12-22): Stacks, then each
/// stack, then its screens. It starts closed, and opening one stack closes the last.
struct StacksSection: View {
    let stacks: [AppArea]
    /// Everyday staff read "All tools", as on the website.
    var title: LocalizedStringKey = "Stacks"
    @State private var showing = false
    @State private var open: String?

    var body: some View {
        if !stacks.isEmpty {
            DisclosureGroup(isExpanded: $showing) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(stacks) { stack in
                        Divider()
                        DisclosureGroup(isExpanded: isOpen(stack)) {
                            screens(of: stack)
                        } label: {
                            Text(verbatim: stack.name)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                    }
                }
                .padding(.top, 8)
            } label: {
                HStack {
                    Label(title, systemImage: "square.stack.3d.up")
                        .font(.headline)
                    Spacer()
                    Text(verbatim: "\(stacks.count)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(.primary)
                .frame(minHeight: 44)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .pane()
        }
    }

    private func screens(of stack: AppArea) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(stack.screens) { screen in
                NavigationLink(value: Route.screen(screen)) {
                    Label(screen.title, systemImage: screen.symbol)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(.leading, 12)
        .padding(.bottom, 8)
    }

    /// Someone with a single stack sees its screens as soon as Stacks opens.
    private func isOpen(_ stack: AppArea) -> Binding<Bool> {
        Binding(get: { stacks.count == 1 || open == stack.id },
                set: { open = $0 ? stack.id : nil })
    }
}

/// Says once, at the foot of a Payroll screen, where Payroll's steps are taken.
private struct OnTheWebsiteFooter: View {
    var body: some View {
        Section {
            Label(OnTheWebsite.payroll, systemImage: "lock.shield")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: Payroll

struct PayrollHomeView: View {
    @State private var home: PayrollHome?
    @State private var problem: String?
    @State private var allPaychecks = false

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    Section { Text(home.reason ?? "Payroll staff and the chief over Payroll see Payroll.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading Payroll") }
                }
            }
        }
        .glassList()
        .navigationTitle("Payroll")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ home: PayrollHome) -> some View {
        Section {
            LabeledContent("People paid", value: "\(home.peoplePaid)")
            LabeledContent("Not in a pay group", value: "\(home.notInAGroup)")
            LabeledContent("Open runs", value: "\(home.openRuns)")
            LabeledContent("Blocking exceptions", value: "\(home.blocking)")
        }
        Section {
            if home.openRunRows.isEmpty {
                Text("No pay run is open.").foregroundStyle(.secondary)
            }
            ForEach(home.openRunRows) { run in
                NavigationLink(value: Route.payRun(run.id)) {
                    PayRunRowView(run: run)
                }
            }
            NavigationLink(value: Route.screen(AppArea.Screen(stack: "business_office", screen: "Pay runs", title: "Pay runs", symbol: "list.bullet.rectangle"))) {
                Label("Every pay run and paycheck", systemImage: "list.bullet.rectangle")
            }
        } header: {
            Text("Who's on first")
        }
        Section {
            ForEach(home.ready) { item in
                Label {
                    Text(item.text)
                } icon: {
                    Image(systemName: item.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .foregroundStyle(item.ok ? Color.green : Color.orange)
                }
                .font(.subheadline)
            }
            Text("Direct deposit waits for the bank's file layout, so every paycheck is a numbered check. Withholding orders are recorded, not deducted.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } header: {
            Text("Before money moves")
        }
        Section {
            if home.adjustments.isEmpty {
                Text("None. An adjustment is a one-time amount added to or taken from a person's next check.")
                    .foregroundStyle(.secondary)
            }
            ForEach(home.adjustments) { adjustment in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(adjustment.person).fontWeight(.semibold)
                        Spacer()
                        Text(adjustment.amount)
                    }
                    if !adjustment.note.isEmpty { Text(adjustment.note).font(.subheadline) }
                    Text(adjustmentDetail(adjustment))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("One-time adjustments")
        } footer: {
            Text("Whoever entered an adjustment can't approve it, and no one approves their own.")
        }
        Section {
            ForEach(home.rates) { rate in
                VStack(alignment: .leading, spacing: 2) {
                    Text(rate.name)
                    Text("\(rate.publisher): \(rate.document)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(rate.published ? "Published · checked \(PlainDay.words(rate.checked))" : "Not published yet")
                        .font(.footnote)
                        .foregroundStyle(rate.published ? Color.secondary : Color.orange)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Where the rates come from")
        } footer: {
            Text("The same official rates for every district, loaded by the district's software and never typed in here.")
        }
        Section {
            NavigationLink(value: Route.screen(AppArea.Screen(stack: "business_office", screen: "Payroll setup", title: "Payroll setup", symbol: "person.2.badge.gearshape"))) {
                Label("Payroll setup", systemImage: "person.2.badge.gearshape")
            }
        }
        OnTheWebsiteFooter()
    }

    private func adjustmentDetail(_ a: PayAdjustment) -> String {
        var parts = ["Entered by \(a.enteredBy)", a.status]
        if let by = a.approvedBy { parts.append("approved by \(by)") }
        if let run = a.paidRun { parts.append("paid in \(run)") }
        if a.mayApprove { parts.append("yours to approve on the website") }
        return parts.joined(separator: " · ")
    }

    private func load() async {
        do {
            home = PayrollHome(json: try await Backend.shared.call(.payroll_app, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

struct PayRunRowView: View {
    let run: PayRunRow

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("\(run.id) · \(run.group)").fontWeight(.semibold)
                Spacer()
                Text(run.status)
                    .font(.footnote)
                    .foregroundStyle(run.blocking > 0 ? Color.orange : Color.secondary)
            }
            Text(run.detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if run.isOpen, !run.step.isEmpty {
                Text(run.mine ? "Yours: \(run.step)" : "\(run.step) With \(run.who).")
                    .font(.footnote)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Pay runs

struct PayRunsView: View {
    @State private var home: PayrollHome?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    Section {
                        if home.runs.isEmpty { Text("No pay runs yet.").foregroundStyle(.secondary) }
                        ForEach(home.runs) { run in
                            NavigationLink(value: Route.payRun(run.id)) {
                                PayRunRowView(run: run)
                            }
                        }
                    } header: {
                        Text("Pay runs")
                    } footer: {
                        Text("Draft, submit, approve, release. Three people at least, and each step is checked by the district.")
                    }
                    Section {
                        if home.paychecks.isEmpty {
                            Text("None yet. Releasing a run issues its paychecks.").foregroundStyle(.secondary)
                        }
                        ForEach(home.paychecks) { check in
                            PaycheckRow(check: check)
                        }
                    } header: {
                        Text("Paychecks")
                    } footer: {
                        Text("Whoever released a paycheck can't void it. A voided paycheck is paid again by a run for that person alone.")
                    }
                    OnTheWebsiteFooter()
                } else if let home {
                    Section { Text(home.reason ?? "Payroll staff and the chief over Payroll see pay runs.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading pay runs") }
                }
            }
        }
        .glassList()
        .navigationTitle("Pay runs")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            home = PayrollHome(json: try await Backend.shared.call(.payroll_app, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

struct PaycheckRow: View {
    let check: Paycheck

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(check.person).fontWeight(.semibold)
                Spacer()
                Text(check.net)
            }
            Text("Check \(check.number) · \(PlainDay.words(check.payDate)) · \(check.run) · \(check.status)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let reason = check.voidReason, !reason.isEmpty {
                Text("Voided: \(reason)").font(.footnote)
            }
            if let again = check.reissuedAs {
                Text("Reissued in \(again)").font(.footnote)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: One pay run

struct PayRunView: View {
    let id: String

    @State private var search = ""
    @State private var card: PayRunCard?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let card, card.allowed {
                    content(card)
                } else if let card {
                    Section { Text(card.reason ?? "There is no such pay run.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Running the checks") }
                }
            }
        }
        .glassList()
        .searchable(text: $search, prompt: "Find a person")
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: search) {
            if card != nil {
                do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            }
            await load()
        }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ card: PayRunCard) -> some View {
        if let check = card.review.card {
            Section {
                CheckCardView(card: check)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
        if let next = card.next {
            WhoIsNextSection(next: next)
        }
        if !card.glance.isEmpty {
            Section {
                ForEach(card.glance) { LabeledContent($0.label, value: $0.value) }
            } header: {
                Text("Against the last run")
            }
        }
        if !card.exceptions.isEmpty {
            Section {
                ForEach(card.exceptions) { e in
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.person).fontWeight(.semibold)
                            Text(e.message).font(.subheadline)
                        }
                    } icon: {
                        Image(systemName: e.blocking ? "xmark.octagon.fill" : "eye")
                            .foregroundStyle(e.blocking ? Color.red : Color.secondary)
                    }
                    .accessibilityLabel(Text(e.blocking ? "Blocks the run. \(e.person): \(e.message)" : "To review. \(e.person): \(e.message)"))
                }
            } header: {
                if card.blockingCount > 0 {
                    Text("Exceptions: \(card.blockingCount) blocking")
                } else {
                    Text("Exceptions to review")
                }
            }
        }
        Section {
            ForEach(card.people) { person in
                DisclosureGroup {
                    ForEach(person.lines) { line in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text("\(line.code) · \(PayRunCard.kindWord(line.kind))")
                                Spacer()
                                Text(line.amount)
                            }
                            if !line.explanation.isEmpty {
                                Text(line.explanation)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                } label: {
                    HStack {
                        Text(person.name)
                        Spacer()
                        Text("Net \(person.net)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Who it pays")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let shown = card.shown { Text(shown) }
                Text("Each line says where its number came from.")
            }
        }
        if !card.sources.isEmpty {
            Section {
                ForEach(card.sources, id: \.self) { Text($0).font(.footnote) }
            } header: {
                Text("What its tax and TRS lines rest on")
            }
        }
        if !card.paychecks.isEmpty {
            Section {
                ForEach(card.paychecks) { PaycheckRow(check: $0) }
            } header: {
                Text("Paychecks")
            }
        }
        OnTheWebsiteFooter()
    }

    private func load() async {
        do {
            card = PayRunCard(json: try await Backend.shared.call(.payroll_run_app, PayRunCard.args(id, search: search)), run: id)
            problem = nil
        } catch is CancellationError {
            return
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: Payroll setup

struct PayrollSetupView: View {
    @State private var setup: PayrollSetup?
    @State private var problem: String?
    @State private var search = ""

    var body: some View {
        List {
            GlassRows {
                if let setup, setup.allowed {
                    Section {
                        if setup.people.isEmpty { Text("No one by that name.").foregroundStyle(.secondary) }
                        ForEach(setup.people) { person in
                            NavigationLink(value: Route.payrollPerson(person.id)) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(person.name).fontWeight(.semibold)
                                    Text([person.group ?? "No pay group", person.pay, "TRS: \(PayrollSetup.flag(person.trs))", person.status]
                                        .filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } header: {
                        Text("Who is paid")
                    } footer: {
                        VStack(alignment: .leading, spacing: 4) {
                            if let shown = setup.shown(searching: !search.isEmpty) { Text(shown) }
                            Text("Pay rates, hours and unpaid days come from HR. Payroll never sets pay, and HR never pays.")
                        }
                    }
                    codes("Pay groups", setup.groups)
                    codes("Earnings codes", setup.earnings)
                    codes("Deduction codes", setup.deductions)
                    OnTheWebsiteFooter()
                } else if let setup {
                    Section { Text(setup.reason ?? "Payroll staff and the chief over Payroll see Payroll setup.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading Payroll setup") }
                }
            }
        }
        .glassList()
        .searchable(text: $search, prompt: "Find a person")
        .navigationTitle("Payroll setup")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: search) {
            if setup != nil {
                do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            }
            await load()
        }
        .refreshable { await load() }
    }

    @ViewBuilder private func codes(_ title: String, _ list: [PayrollSetup.Code]) -> some View {
        Section {
            if list.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
            ForEach(list) { code in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(code.code) · \(code.name)")
                    if !code.detail.isEmpty {
                        Text(code.detail).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text(title)
        }
    }

    private func load() async {
        do {
            setup = PayrollSetup(json: try await Backend.shared.call(.payroll_setup_app, PayrollSetup.args(search: search)))
            problem = nil
        } catch is CancellationError {
            return
        } catch {
            problem = Assistant.message(error)
        }
    }
}

struct PayrollPersonView: View {
    let id: String

    @State private var person: PayrollPerson?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let person, person.allowed {
                    Section {
                        ForEach(Array(person.facts.enumerated()), id: \.offset) { _, fact in
                            LabeledContent(fact.0, value: fact.1)
                        }
                    }
                    Section {
                        if person.deductions.isEmpty { Text("None").foregroundStyle(.secondary) }
                        ForEach(person.deductions, id: \.self) { Text($0) }
                    } header: {
                        Text("Deductions")
                    }
                    if let orders = person.orders {
                        Section {
                            if orders.isEmpty { Text("None").foregroundStyle(.secondary) }
                            ForEach(orders, id: \.self) { Text($0) }
                        } header: {
                            Text("Withholding orders")
                        } footer: {
                            Text("Recorded, not deducted. Only Managers in Payroll read orders.")
                        }
                    }
                    OnTheWebsiteFooter()
                } else if let person {
                    Section { Text(person.reason ?? "That person is not paid through Payroll.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle(person?.name ?? "Payroll")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        do {
            person = PayrollPerson(json: try await Backend.shared.call(.payroll_person_app, .object(["p_person": .string(id)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}
