import XCTest
@testable import OpenspotCore

final class PublishStateTests: XCTestCase {
    func testASpotNeverPublishedOffersPublish() {
        let item = yours(published: nil, version: nil, isEdited: false)

        XCTAssertEqual(item.publishState, .notPublished)
        XCTAssertEqual(item.publishState?.title, "Not published")
        XCTAssertEqual(item.offer, .publish(nil))
        XCTAssertEqual(HubOffer.publish(nil).title, "Publish")
        XCTAssertNil(item.mark)
    }

    func testAPublishedSpotWithNoChangeShowsItsStandingAndOffersNothing() {
        let waiting = yours(published: PublishedRelease(version: 3, standing: .waiting), version: 3, isEdited: false)
        let approved = yours(published: PublishedRelease(version: 3, standing: .approved), version: 3, isEdited: false)

        XCTAssertEqual(waiting.publishState?.title, "Version 3 waiting for review")
        XCTAssertEqual(approved.publishState?.title, "Version 3 approved")
        XCTAssertNil(waiting.offer)
        XCTAssertNil(approved.offer)
        XCTAssertNil(approved.mark)
    }

    func testAnEditAfterAPublishOffersTheNextVersionAndMarksTheRow() {
        let item = yours(published: PublishedRelease(version: 3, standing: .approved), version: 3, isEdited: true)

        XCTAssertEqual(item.publishState, .changed(since: 3, next: 4))
        XCTAssertEqual(item.publishState?.title, "Changed since Version 3")
        XCTAssertEqual(item.offer, .publish(4))
        XCTAssertEqual(HubOffer.publish(4).title, "Publish Version 4")
        XCTAssertEqual(item.mark, .changed)
    }

    func testAVersionSignedButNotPublishedOffersThatVersion() {
        let item = yours(published: PublishedRelease(version: 3, standing: .approved), version: 4, isEdited: false)

        XCTAssertEqual(item.publishState, .changed(since: 3, next: 4))
    }

    func testARejectedReleaseNeedsAChangeBeforeItPublishesAgain() {
        let rejected = yours(published: PublishedRelease(version: 3, standing: .rejected("It reads the clipboard.")), version: 3, isEdited: false)
        let fixed = yours(published: PublishedRelease(version: 3, standing: .rejected("It reads the clipboard.")), version: 3, isEdited: true)

        XCTAssertEqual(rejected.publishState?.title, "Version 3 rejected")
        XCTAssertEqual(rejected.publishState?.reason, "It reads the clipboard.")
        XCTAssertNil(rejected.offer)
        XCTAssertEqual(fixed.offer, .publish(4))
    }

    func testAPublishShowsItsPressWhileItRuns() {
        var item = yours(published: nil, version: nil, isEdited: false)
        item.isPublishing = true

        XCTAssertEqual(item.offer, .publishing)
        XCTAssertTrue(HubOffer.publishing.isBusy)
    }

    func testASpotOfOpenspotHasNoPublishState() {
        var item = yours(published: nil, version: nil, isEdited: false)
        item.location = .openspot
        item.publishState = nil

        XCTAssertNil(item.offer)
    }

    private func yours(published: PublishedRelease?, version: Int?, isEdited: Bool) -> HubListItem {
        var item = HubListItem(id: "cups", kind: .spot(Spot(id: "cups", name: "Cups", url: URL(fileURLWithPath: "/cups.spot"))), title: "Cups", line: "")
        item.location = .yours
        item.publishState = PublishState(published: published, version: version, isEdited: isEdited)
        return item
    }
}
