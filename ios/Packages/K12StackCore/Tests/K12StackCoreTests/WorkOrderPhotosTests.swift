import XCTest
@testable import K12StackCore

final class WorkOrderPhotosTests: XCTestCase {
    private let org = "11111111-2222-3333-4444-555555555555"
    private var sha: String { String(repeating: "ab", count: 32) }

    func testOnlyPathsTheServerHandsOutAreUsed() {
        XCTAssertTrue(ServerRequests.isPhotoPath("\(org)/WO-1047/\(sha).jpg"))
        XCTAssertTrue(ServerRequests.isPhotoPath("\(org)/WO-1047/\(sha).heic"))
        XCTAssertTrue(ServerRequests.isPhotoPath("\(org)/IT-2031/\(sha).jpg"))
        XCTAssertFalse(ServerRequests.isPhotoPath("\(org)/IT-/\(sha).jpg"))
        XCTAssertFalse(ServerRequests.isPhotoPath("\(org)/PO-2031/\(sha).jpg"))
        XCTAssertFalse(ServerRequests.isPhotoPath("\(org)/WO-1047/\(sha).exe"))
        XCTAssertFalse(ServerRequests.isPhotoPath("\(org)/WO-1047/../\(sha).jpg"))
        XCTAssertFalse(ServerRequests.isPhotoPath("\(org)/WO-/\(sha).jpg"))
        XCTAssertFalse(ServerRequests.isPhotoPath("not-an-org/WO-1047/\(sha).jpg"))
        XCTAssertFalse(ServerRequests.isPhotoPath("\(org)/WO-1047/\(sha.uppercased()).jpg"))
        XCTAssertFalse(ServerRequests.isPhotoPath("\(org)/WO-1047/abc.jpg"))
    }

    func testTheListKeepsOnlyRealPhotos() {
        let reply = JSONValue.object([
            "allowed": .bool(true), "may_add": .bool(true), "most": .number(12),
            "photos": .array([
                .object(["path": .string("\(org)/WO-1047/\(sha).jpg"), "at": .string("2026-12-16"), "mine": .bool(true)]),
                .object(["path": .string("https://elsewhere.example/x.jpg")]),
            ]),
        ])
        let photos = WorkOrderPhotos(json: reply)
        XCTAssertTrue(photos.mayAdd)
        XCTAssertEqual(photos.photos.count, 1)
        XCTAssertTrue(photos.photos[0].mine)
        XCTAssertFalse(photos.isFull)
    }

    func testRefusedMeansNoAdding() {
        let photos = WorkOrderPhotos(json: .object(["allowed": .bool(false), "may_add": .bool(true), "reason": .string("No.")]))
        XCTAssertFalse(photos.mayAdd)
        XCTAssertEqual(photos.reason, "No.")
    }

    func testUploadGoesOnlyToThePhotoBucket() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://example.org", key: "sb_publishable_test"))
        let path = "\(org)/WO-1047/\(sha).jpg"
        let up = try XCTUnwrap(requests.uploadPhoto(Data([1, 2, 3]), path: path, accessToken: "t"))
        XCTAssertEqual(up.httpMethod, "POST")
        XCTAssertEqual(up.url?.path, "/storage/v1/object/work-order-photos/\(path)")
        XCTAssertEqual(up.value(forHTTPHeaderField: "Content-Type"), "image/jpeg")
        let down = try XCTUnwrap(requests.downloadPhoto(path: path, accessToken: "t"))
        XCTAssertEqual(down.url?.path, "/storage/v1/object/authenticated/work-order-photos/\(path)")
        XCTAssertNil(requests.uploadPhoto(Data(), path: "../secrets", accessToken: "t"))
        XCTAssertNil(requests.downloadPhoto(path: "\(org)/other/\(sha).jpg", accessToken: "t"))
    }

    func testATicketsPhotosUseTheTicketsCalls() {
        XCTAssertEqual(WorkOrderPhotos.listCall("IT-2031"), .it_ticket_photos)
        XCTAssertEqual(WorkOrderPhotos.pathCall("IT-2031"), .it_ticket_photo_path)
        XCTAssertEqual(WorkOrderPhotos.addCall("IT-2031"), .add_it_ticket_photo)
        XCTAssertEqual(WorkOrderPhotos.listCall("WO-1047"), .work_order_photos)
        XCTAssertEqual(WorkOrderPhotos.pathCall("WO-1047"), .work_order_photo_path)
        XCTAssertEqual(WorkOrderPhotos.addCall("WO-1047"), .add_work_order_photo)
    }

    func testHexIsLowerCase() {
        XCTAssertEqual(WorkOrderPhotos.hex([0xAB, 0x01]), "ab01")
    }
}
