import Foundation

// More lists as records to share (2026-12-23, docs/work-orders/2026-12-23-web-and-phone-in-step.md), so every list the
// website has cleared for download has the same button on the phone. Each holds what its rows show and what the website's
// own table holds, never a person's contact details. The button, the server's question and the file are ListDownload's.

extension ListDownload {
    // MARK: Work orders

    public static func records(_ orders: [DistrictWork.Row]) -> [Record] {
        orders.map { order in
            let facts: [[String]] = [["Where", order.place], ["Priority", order.priority], ["Waiting on", order.waitingOn ?? ""],
                                     ["Assigned", order.assignee ?? ""], ["Deadline", MaintenanceScreens.slaWords(order.sla) ?? ""]]
            return Record(title: order.id, detail: order.title, status: order.status, facts: facts)
        }
    }

    public static func records(_ orders: [MaintenanceScreens.OrderLine]) -> [Record] {
        orders.map { order in
            let facts: [[String]] = [["Campus", order.campus ?? ""], ["Priority", order.priority], ["Assigned", order.assignee ?? ""], ["Deadline", MaintenanceScreens.slaWords(order.sla) ?? ""]]
            return Record(title: order.id, detail: order.title, status: order.status, facts: facts)
        }
    }

    public static func records(_ counts: [MaintenanceScreens.CategoryCount]) -> [Record] {
        counts.map { count in
            Record(title: count.category, facts: [["Open", String(count.open)]])
        }
    }

    public static func records(_ checklists: [MaintenanceScreens.Checklist]) -> [Record] {
        checklists.map { checklist in
            let last: String = checklist.lastDone == nil ? "" : MaintenanceScreens.dayWords(checklist.lastDone)
            let due: String = checklist.dueOn == nil ? "" : MaintenanceScreens.dayWords(checklist.dueOn)
            let facts: [[String]] = [["Campus", checklist.campus ?? ""], ["Area", checklist.area], ["Last", last], ["Due", due]]
            return Record(title: checklist.name, detail: checklist.basis, status: checklist.state, facts: facts)
        }
    }

    public static func records(_ results: [MaintenanceScreens.InspectionResult]) -> [Record] {
        results.map { result in
            let facts: [[String]] = [["When", MaintenanceScreens.dayWords(result.performedAt)], ["Campus", result.campus ?? ""], ["Area", result.area],
                                     ["Inspector", result.inspector ?? ""], ["Failed", result.failed.joined(separator: "; ")], ["Follow-up", result.followUp ?? ""]]
            return Record(title: result.name, status: result.status, facts: facts)
        }
    }

    /// The score's column is not called Health: the server stops a file with a health column, which is a person's.
    public static func records(_ campuses: [MaintenanceScreens.CampusHealth]) -> [Record] {
        campuses.map { campus in
            let facts: [[String]] = [["Zone", campus.zone ?? ""], ["Score", String(campus.health)], ["Emergency", String(campus.emergency)],
                                     ["High", String(campus.high)], ["Medium", String(campus.medium)], ["Late", String(campus.late)],
                                     ["Failing inspections", String(campus.failingInspections)], ["PM overdue", String(campus.pmOverdue)],
                                     ["FCI", MaintenanceScreens.fciWords(campus.fci)]]
            return Record(title: campus.name, status: campus.fciBand, facts: facts)
        }
    }

    public static func records(_ campuses: [Cleanliness.Campus]) -> [Record] {
        campuses.map { campus in
            let average: String = campus.average.map { Cleanliness.number($0) } ?? ""
            let last: String = campus.lastDay.map { PlainDay.words($0) } ?? "Never"
            let facts: [[String]] = [["Level", average], ["At target", "\(campus.met) of \(campus.rated)"], ["Lowest area", campus.worst ?? ""],
                                     ["Last inspected", last], ["Follow-up", campus.followUp ?? ""]]
            return Record(title: campus.name, detail: campus.levelName, status: campus.due ? "Due" : nil, facts: facts)
        }
    }

    public static func records(_ areas: [Cleanliness.AreaScore]) -> [Record] {
        areas.map { area in
            let facts: [[String]] = [["Target", String(area.target)], ["Level", Cleanliness.number(area.average)], ["At target", "\(area.met) of \(area.rated)"]]
            return Record(title: area.area, facts: facts)
        }
    }

    // MARK: Rentals

    public static func records(_ orgs: [RentalsScreens.Org]) -> [Record] {
        orgs.map { org in
            let insured: String = org.insuranceExpires.map { PlainDay.words($0) } ?? "None on file"
            let facts: [[String]] = [["Rate class", org.rateClass], ["Insurance to", insured], ["Bookings", String(org.bookings)], ["Waiting for a decision", String(org.waiting)]]
            return Record(title: org.name, status: org.status, facts: facts)
        }
    }

    public static func records(_ revenue: [RentalsScreens.Revenue]) -> [Record] {
        revenue.map { row in
            let facts: [[String]] = [["Month", row.monthWords], ["Bookings", String(row.bookings)], ["Hours", RentalsScreens.amountText(row.hours)]]
            return Record(title: RentalsScreens.place(row.venue, row.campus), value: RentalsScreens.money(row.billed), facts: facts)
        }
    }

    // MARK: Projects

    public static func records(_ propositions: [ProjectsScreens.Proposition]) -> [Record] {
        propositions.map { p in
            let facts: [[String]] = [["Authorized", ProjectsScreens.dollars(p.authorized)], ["Sold", ProjectsScreens.dollars(p.sold)], ["Budgeted", ProjectsScreens.dollars(p.budgeted)],
                                     ["Committed", ProjectsScreens.dollars(p.committed)], ["Spent", ProjectsScreens.dollars(p.spent)]]
            return Record(title: p.name, facts: facts)
        }
    }

    public static func records(_ programs: [ProjectsScreens.Program]) -> [Record] {
        programs.map { program in
            let facts: [[String]] = [["Kind", program.kind], ["Election", ProjectsScreens.day(program.electionDate)], ["Board action", program.boardAction ?? ""]]
            return Record(title: program.name, facts: facts)
        }
    }

    public static func records(_ sources: [ProjectsScreens.Source]) -> [Record] {
        sources.map { source in
            let facts: [[String]] = [["Kind", source.kind], ["Authorized", ProjectsScreens.dollars(source.authorized)], ["Sold", ProjectsScreens.dollars(source.sold)],
                                     ["Not yet sold", ProjectsScreens.dollars(source.unsold)]]
            return Record(title: source.name, detail: source.purpose, facts: facts)
        }
    }

    public static func records(_ sales: [ProjectsScreens.Sale]) -> [Record] {
        sales.map { sale in
            let facts: [[String]] = [["Proposition", sale.fund], ["Sold", ProjectsScreens.day(sale.saleDate)], ["Note", sale.note ?? ""]]
            return Record(title: "Series \(sale.id)", value: ProjectsScreens.dollars(sale.par), facts: facts)
        }
    }

    public static func records(_ rfis: [ProjectsScreens.RFI]) -> [Record] {
        rfis.map { rfi in
            let facts: [[String]] = [["Project", rfi.projectName], ["Ball in court", rfi.ball], ["Due", ProjectsScreens.day(rfi.dueOn)]]
            return Record(title: rfi.id, detail: rfi.subject, status: rfi.status, facts: facts)
        }
    }

    public static func records(_ submittals: [ProjectsScreens.Submittal]) -> [Record] {
        submittals.map { sub in
            let facts: [[String]] = [["Project", sub.projectName], ["Revision", String(sub.revision)], ["Ball in court", sub.ball], ["Due", ProjectsScreens.day(sub.dueOn)]]
            return Record(title: sub.spec, detail: sub.title, status: sub.status, facts: facts)
        }
    }

    public static func records(_ items: [ProjectsScreens.ReportItem]) -> [Record] {
        items.map { item in
            let facts: [[String]] = [["Project", item.projectName], ["Date", ProjectsScreens.day(item.on)], ["Board action", item.boardAction ?? ""]]
            return Record(title: item.ref, detail: item.description, value: ProjectsScreens.dollars(item.amount), facts: facts)
        }
    }

    // MARK: Energy

    public static func records(_ meters: [EnergyScreens.Meter]) -> [Record] {
        meters.map { meter in
            let facts: [[String]] = [["Account", meter.accountNumber], ["Unit", meter.unit], ["Under", meter.under ?? ""], ["Serves", meter.serves.joined(separator: ", ")], ["Data", meter.dataWords]]
            return Record(title: meter.number, detail: meter.name, facts: facts)
        }
    }

    public static func records(_ costs: [EnergyScreens.Cost]) -> [Record] {
        costs.map { cost in
            Record(title: cost.label, value: EnergyScreens.money(cost.cost))
        }
    }

    public static func records(_ sites: [EnergyScreens.BudgetSite]) -> [Record] {
        sites.map { site in
            let toDate: String = site.budgetToDate.map { EnergyScreens.money($0) } ?? "Not set"
            let spent: String = site.actual.map { EnergyScreens.money($0) } ?? ""
            let year: String = site.budgetYear.map { EnergyScreens.money($0) } ?? ""
            let facts: [[String]] = [["Budget to date", toDate], ["Spent", spent], ["Full-year budget", year], ["Weather station", site.weatherStation ?? "None"],
                                     ["Numbers", site.sample ? "Sample" : ""]]
            return Record(title: site.label, status: site.varianceWords, facts: facts)
        }
    }

    public static func records(_ forecasts: [EnergyScreens.Forecast]) -> [Record] {
        forecasts.map { forecast in
            let expected: String = forecast.expected.map { EnergyScreens.money($0) } ?? "No forecast"
            let range: String = forecast.expected == nil ? "" : forecast.rangeWords
            let facts: [[String]] = [["Utility", EnergyScreens.commodityWords(forecast.commodity)], ["Likely range", range], ["How it was worked out", forecast.basisWords]]
            return Record(title: forecast.accountNumber, detail: forecast.provider, value: expected, facts: facts)
        }
    }

    // MARK: Technology

    public static func records(_ supplies: [TechnologyScreens.Supply]) -> [Record] {
        supplies.map { supply in
            let facts: [[String]] = [["Item", supply.key], ["On hand", TechnologyScreens.figure(supply.onHand)], ["Reorder at", TechnologyScreens.figure(supply.reorderPoint)],
                                     ["Order quantity", TechnologyScreens.figure(supply.reorderQty)], ["Used, 90 days", TechnologyScreens.figure(supply.used90)],
                                     ["Days of stock", supply.coverDays.map { String($0) } ?? ""], ["Unit cost", TechnologyScreens.money(supply.unitCost, cents: true)]]
            return Record(title: supply.name, status: supply.rec.verdict, facts: facts)
        }
    }

    public static func records(_ backlog: [TechnologyScreens.SiteBacklog]) -> [Record] {
        backlog.map { site in
            let facts: [[String]] = [["Past life", String(site.backlog)], ["Backlog", TechnologyScreens.money(site.backlogCost)], ["Due in 5 years", TechnologyScreens.money(site.dueCost)]]
            return Record(title: site.site, facts: facts)
        }
    }

    /// Who a device is assigned to stays out: it can be a student.
    public static func records(_ equipment: [TechnologyScreens.EquipmentRow]) -> [Record] {
        equipment.map { row in
            let facts: [[String]] = [["Campus", row.site], ["Age", row.ageWords], ["Replacement cost", TechnologyScreens.money(row.replacementCost)], ["Priority", String(Int(row.score.rounded()))]]
            return Record(title: row.tag, detail: row.name, facts: facts)
        }
    }

    public static func records(_ lines: [TechnologyScreens.PlanLine]) -> [Record] {
        lines.map { line in
            let facts: [[String]] = [["Planned", line.plannedWords], ["Comes due", "FY\(line.dueFY)"], ["Category", TechnologyScreens.group(line.category)], ["Campus", line.site],
                                     ["Priority", String(Int(line.score.rounded()))], ["Why", line.reason]]
            return Record(title: line.tag, detail: line.name, value: TechnologyScreens.money(line.cost), facts: facts)
        }
    }

    public static func records(_ requests: [TechnologyScreens.Request]) -> [Record] {
        requests.map { request in
            let result: String = request.stage == "received" ? "Received" : request.status
            return Record(title: request.id, detail: request.title, value: TechnologyScreens.money(request.amount, cents: true), status: result, facts: [["Note", request.note]])
        }
    }

    // MARK: What the rules ask

    public static func records(_ sources: [SafetyScreens.Source]) -> [Record] {
        sources.map { source in
            let read: String = source.readOn.map { PlainDay.words($0) } ?? "Not read"
            return Record(title: source.citation, detail: source.title, facts: [["Kind", source.kind], ["Read on", read], ["What was read", source.read ?? ""], ["Page", source.url ?? ""]])
        }
    }

    public static func records(_ sources: [TRRules.Source]) -> [Record] {
        sources.map { source in
            let read: String = source.readOn.map { PlainDay.words($0) } ?? "Not read"
            return Record(title: source.citation, detail: source.title, facts: [["Kind", source.kind], ["Read on", read], ["What was read", source.read ?? ""], ["Page", source.url ?? ""]])
        }
    }
}
