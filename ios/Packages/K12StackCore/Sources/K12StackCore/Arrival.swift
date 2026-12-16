import Foundation

/// "Your technician is on site" (Facilities 0236): which campuses the phone watches for, and what it sends.
///
/// The phone watches only the campuses of work orders assigned to the technician that are still waiting on a visit,
/// and only while the technician has arrival notices on. Reaching one sends the work orders' numbers, nothing else:
/// not where the phone is, not when it leaves. The server decides whether anyone is told (work hours, once a day).
public struct ArrivalCampus: Sendable, Equatable {
    public let key: String
    public let latitude: Double
    public let longitude: Double
    public let workOrders: [String]
}

public enum ArrivalPlan {
    /// How close counts as on campus, in meters: a school's grounds, not the street outside.
    public static let radius: Double = 150
    /// The phone watches at most this many places at once (Core Location allows 20 for an app).
    public static let most = 20

    /// The campuses to watch, nearest due work first, from the technician's own list.
    public static func campuses(from list: WorkOrderList) -> [ArrivalCampus] {
        var order: [String] = []
        var byCampus: [String: (Campus, [String])] = [:]
        for item in list.mine where item.mine && waitsOnVisit(item) {
            guard let campus = item.campus, campus.hasMapPoint, campus.latitude != nil, campus.longitude != nil else { continue }
            if byCampus[campus.key] == nil { order.append(campus.key); byCampus[campus.key] = (campus, []) }
            byCampus[campus.key]?.1.append(item.id)
        }
        return order.prefix(most).compactMap { key in
            guard let (campus, ids) = byCampus[key], let lat = campus.latitude, let lon = campus.longitude else { return nil }
            return ArrivalCampus(key: key, latitude: lat, longitude: lon, workOrders: ids)
        }
    }

    public static func waitsOnVisit(_ order: WorkOrder) -> Bool {
        !order.isDone && order.status != "On hold"
    }

    public static func args(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }
    public static func switchArgs(_ on: Bool) -> JSONValue { .object(["p_on": .bool(on)]) }

    /// What the technician reads before turning it on, and beside the switch.
    public static let disclosure = "When you reach the campus of a work order assigned to you, during work hours, the person who opened it is told you are on site. Only that is sent: not where you are, and not when you leave."
}
