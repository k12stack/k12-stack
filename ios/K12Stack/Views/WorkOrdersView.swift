import K12StackCore
import SwiftUI

/// The technician's work orders, and for a Facilities manager the new ones nobody has yet. The list and what
/// each person may do with it come from the server (my_work_orders).
struct WorkOrdersView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            // Each row on its own pane, with its due color on the edge (0299): red past due, yellow due within 24
            // hours, green with time to do it.
            Group {
                if let list = model.workOrders {
                    if let next = list.next {
                        Section("Next up") {
                            NavigationLink(value: Route.workOrder(next.id)) {
                                WorkOrderRow(order: next, showsAssignee: false)
                            }
                            .listRowBackground(RowPane(due: next.dueStatus()))
                        }
                    }
                    let later = Array(list.open.dropFirst())
                    if !later.isEmpty {
                        Section("Also assigned to you") {
                            ForEach(later) { order in
                                NavigationLink(value: Route.workOrder(order.id)) {
                                    WorkOrderRow(order: order, showsAssignee: false)
                                }
                                .listRowBackground(RowPane(due: order.dueStatus()))
                            }
                        }
                    }
                    if list.open.isEmpty {
                        Section {
                            Text("Nothing is assigned to you right now.")
                                .foregroundStyle(.secondary)
                                .listRowBackground(RowPane())
                        }
                    }
                    Section {
                        NavigationLink {
                            AllWorkOrdersView()
                        } label: {
                            Label("Find any work order", systemImage: "magnifyingglass")
                        }
                        .listRowBackground(RowPane())
                    }
                    if list.mayAssign, !list.waiting.isEmpty {
                        Section {
                            ForEach(list.waiting) { order in
                                NavigationLink(value: Route.workOrder(order.id)) {
                                    WorkOrderRow(order: order, showsAssignee: false)
                                }
                                .listRowBackground(RowPane(due: order.dueStatus()))
                            }
                        } header: {
                            Text("New, nobody has them")
                        } footer: {
                            Text(list.waitingTotal > list.waiting.count
                                 ? "Open one to assign it. These are the \(list.waiting.count) due first of \(list.waitingTotal); Find any work order has the rest."
                                 : "Open one to assign it.")
                        }
                    }
                    if !list.finished.isEmpty {
                        Section("Finished this week") {
                            ForEach(list.finished) { order in
                                NavigationLink(value: Route.workOrder(order.id)) {
                                    WorkOrderRow(order: order, showsAssignee: false)
                                }
                                .listRowBackground(RowPane(due: order.dueStatus()))
                            }
                        }
                    }
                } else {
                    Section {
                        Text("Work orders are not part of your job here.")
                            .foregroundStyle(.secondary)
                            .listRowBackground(RowPane())
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Work orders")
        .refreshable { await model.loadWorkOrders() }
        .task { await model.loadWorkOrders() }
    }
}

/// One work order in a list: what, where, and how urgent, with a shape as well as a color.
struct WorkOrderRow: View {
    let order: WorkOrder
    let showsAssignee: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: order.isDone ? "checkmark.circle.fill" : Tone.symbol(order.tone))
                .foregroundStyle(order.isDone ? .green : Tone.color(order.tone))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(order.title)
                    .multilineTextAlignment(.leading)
                Text(([order.id, order.place] + [order.priority, order.status]).filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if !order.isDone, !order.deadline.isEmpty, order.sla != "On track" {
                    Text(order.deadline)
                        .font(.footnote)
                        .foregroundStyle(Tone.color(order.tone))
                }
                if let due = order.dueStatus() {
                    DueBadge(status: due, due: nil)
                        .padding(.top, 2)
                }
                if showsAssignee, let who = order.assignee, !who.isEmpty {
                    Text("Assigned to \(who)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .contextMenu {
            if let campus = order.campus, campus.canGiveDirections {
                Button("Directions to \(campus.name)", systemImage: "car.fill") { Directions.open(to: campus) }
            }
        }
    }
}
