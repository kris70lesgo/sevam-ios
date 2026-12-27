import XCTest

final class ProntoCloneUITests: XCTestCase {
    func testPassOfferOpensPassDetails() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-pass-offer", "-pronto.location.completed", "YES"]
        app.launch()
        let buy = app.buttons["Buy Pass Now"]
        XCTAssertTrue(buy.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Close Sevam Pass offer"].isHittable)
        buy.tap()
        XCTAssertTrue(app.staticTexts["Hourly Service"].waitForExistence(timeout: 10))
        XCTAssertFalse(buy.exists)
    }

    func testDeepCleanNavigationAfterScrolling() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-service", "--preview-service-bottom", "-pronto.location.completed", "YES"]
        app.launchEnvironment["PRONTO_PREVIEW_SERVICE"] = "2"
        app.launch()
        XCTAssertTrue(app.staticTexts["Frequently asked questions"].waitForExistence(timeout: 15))
        let back = app.buttons["Back"]
        XCTAssertTrue(back.isHittable)
        XCTAssertTrue(app.buttons["Share"].isHittable)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "Deep Clean scrolled navigation"
        capture.lifetime = .keepAlways
        add(capture)
        back.tap()
        XCTAssertTrue(app.buttons["Profile"].waitForExistence(timeout: 10))
    }

    func testManualLocationSelectionAndBack() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-location-search"]
        app.launch()
        let city = app.buttons.containing(.staticText, identifier: "Gurugram").firstMatch
        XCTAssertTrue(city.waitForExistence(timeout: 15))
        city.tap()
        XCTAssertTrue(app.staticTexts["Confirm your location"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Confirm and add details"].exists)
        app.buttons["Back"].tap()
        XCTAssertTrue(app.textFields["Search for your location apartment"].waitForExistence(timeout: 10))
    }

    func testHelpTopicsExpandAndReturn() {
        let app = launchApp()
        let profile = app.buttons["Profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15))
        profile.tap()
        let help = app.buttons["profile-tile-CapturedProfileSupport"]
        XCTAssertTrue(help.waitForExistence(timeout: 10))
        help.tap()
        let account = app.buttons.containing(.staticText, identifier: "Account").firstMatch
        XCTAssertTrue(account.waitForExistence(timeout: 10))
        account.tap()
        XCTAssertTrue(app.staticTexts["Help related to account"].waitForExistence(timeout: 10))
        let update = app.buttons.containing(.staticText, identifier: "How do I update a saved address?").firstMatch
        let addAddress = app.buttons.containing(.staticText, identifier: "How do I add a new address?").firstMatch
        XCTAssertTrue(update.exists)
        update.tap()
        addAddress.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "You can find your saved addresses")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "Open Saved addresses from your Profile")).firstMatch.exists)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "Help account expanded"
        capture.lifetime = .keepAlways
        add(capture)
        app.buttons["Back"].tap()
        XCTAssertTrue(account.waitForExistence(timeout: 10))
    }

    func testProfileSaveAndDiscardAcrossLaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-profile", "-pronto.location.completed", "YES"]
        app.launchEnvironment["PRONTO_PROFILE_TEST_SUITE"] = "pronto.test.profile." + UUID().uuidString
        app.launch()
        let edit = app.buttons["Edit profile"]
        XCTAssertTrue(edit.waitForExistence(timeout: 12))
        edit.tap()
        let firstName = app.textFields["First Name"]
        XCTAssertTrue(firstName.waitForExistence(timeout: 6))
        firstName.tap()
        firstName.typeText("Maya")
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Profile Name"].waitForExistence(timeout: 5))
        edit.tap()
        XCTAssertTrue(firstName.waitForExistence(timeout: 6))
        firstName.tap()
        firstName.typeText("Asha")
        app.buttons["Update profile"].tap()
        let ok = app.alerts.buttons["OK"]
        XCTAssertTrue(ok.waitForExistence(timeout: 6))
        ok.tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Asha"].waitForExistence(timeout: 10))
    }

    func testEmptyBookingsFiltersAndHelp() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-bookings", "-pronto.location.completed", "YES"]
        app.launch()
        let empty = app.staticTexts["No bookings found"]
        XCTAssertTrue(empty.waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons["Upcoming"].isSelected)
        app.buttons["Previous"].tap()
        XCTAssertTrue(app.buttons["Previous"].isSelected)
        XCTAssertTrue(empty.isHittable)
        app.buttons["Upcoming"].tap()
        XCTAssertTrue(app.buttons["Upcoming"].isSelected)
        XCTAssertTrue(app.buttons["Help"].isHittable)
        app.buttons["Home"].tap()
        XCTAssertTrue(app.buttons["Wallet"].waitForExistence(timeout: 10))
    }

    func testBookingsFromProfileReturnsToProfile() throws {
        let app = launchApp()
        let profile = app.buttons["Profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15))
        profile.tap()
        let bookings = app.buttons["profile-tile-CapturedProfileBookings"]
        XCTAssertTrue(bookings.waitForExistence(timeout: 15))
        bookings.tap()
        XCTAssertTrue(app.staticTexts["My Bookings"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["Home"].exists)
        app.buttons["Back"].tap()
        XCTAssertTrue(bookings.waitForExistence(timeout: 15))
    }

    func testCartCheckoutUsesLocalBackend() throws {
        guard ProcessInfo.processInfo.environment["PRONTO_RUN_CART_BACKEND_TEST"] == "1" else {
            throw XCTSkip("Requires the isolated local checkout API on port 18946.")
        }
        let marker = UUID().uuidString
        let address = """
        [{"id":"00000000-0000-0000-0000-000000000001","location":{"title":"Gurugram","subtitle":"Haryana, India","latitude":28.4595,"longitude":77.0266},"flat":"101","complete":"Test Building \(marker)","street":"","label":"Home","receiverName":"Test User","phone":"9999999999"}]
        """
        let app = XCUIApplication()
        app.launchArguments = ["--preview-cart", "-pronto.location.completed", "YES",
                               "-pronto.location.address", "101, Test Building \(marker), Gurugram, Haryana, India",
                               "-pronto.addressDetails", String(decoding: try JSONEncoder().encode(address), as: UTF8.self),
                               "-pronto.preferredTip", "0"]
        app.launchEnvironment["PRONTO_API_BASE_URL"] = "http://127.0.0.1:18946"
        app.launchEnvironment["PRONTO_CART_BACKEND"] = "1"
        app.launch()
        app.buttons["Schedule"].tap()
        XCTAssertTrue(app.staticTexts["Service start time"].waitForExistence(timeout: 15))
        app.buttons["Tomorrow"].tap()
        app.buttons["Afternoon"].tap()
        let slot = app.buttons["1:00 pm"]
        XCTAssertTrue(slot.waitForExistence(timeout: 10))
        slot.tap()
        app.buttons["Confirm time"].tap()
        let proceed = app.buttons["Continue"]
        XCTAssertTrue(proceed.waitForExistence(timeout: 10))
        proceed.tap()
        let save = app.buttons["Save local booking"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.tap()
        XCTAssertTrue(app.staticTexts["My Bookings"].waitForExistence(timeout: 15))
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "local-backend-booking-", marker)).firstMatch
        for _ in 0..<30 {
            if card.exists && card.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        let cancel = app.buttons["Cancel demo booking"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        cancel.tap()
        let previous = app.buttons["Previous"]
        XCTAssertTrue(previous.waitForExistence(timeout: 10))
        previous.tap()
        XCTAssertTrue(app.staticTexts["Cancelled"].waitForExistence(timeout: 10))
    }

    func testBathroomCartUsesAvailableDurations() {
        let app = launchApp()
        let card = app.buttons.containing(.staticText, identifier: "Bathroom Cleaning").firstMatch
        for _ in 0..<6 {
            if card.exists && card.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        let add = app.buttons["Add 90 minutes"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        app.buttons["Go to cart"].firstMatch.tap()
        let increase = app.buttons["Increase Bathroom Cleaning"]
        XCTAssertTrue(increase.waitForExistence(timeout: 10))
        increase.tap()
        XCTAssertTrue(app.staticTexts["90"].exists)
        app.buttons["Decrease Bathroom Cleaning"].tap()
        XCTAssertTrue(app.staticTexts["60"].waitForExistence(timeout: 5))
        increase.tap()
        XCTAssertTrue(app.staticTexts["90"].waitForExistence(timeout: 5))
    }

    func testVerifiedCartDurationUsesAvailableOptions() {
        let app = launchApp()
        let card = app.buttons.containing(.staticText, identifier: "Sevam Verified").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        let duration = app.buttons.containing(.staticText, identifier: "90 mins").firstMatch
        XCTAssertTrue(duration.waitForExistence(timeout: 15))
        duration.tap()
        app.buttons["Book Sevam Verified"].tap()
        let consent = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "I consent to this recording")).firstMatch
        XCTAssertTrue(consent.waitForExistence(timeout: 10))
        consent.tap()
        app.buttons["Confirm & Allow Recording"].tap()
        XCTAssertTrue(app.staticTexts["Schedule your services"].waitForExistence(timeout: 15))
        let increase = app.buttons["Increase Sevam Verified"]
        XCTAssertTrue(increase.waitForExistence(timeout: 10))
        increase.tap()
        XCTAssertTrue(app.staticTexts["120"].waitForExistence(timeout: 5))
        increase.tap()
        XCTAssertTrue(app.staticTexts["180"].waitForExistence(timeout: 5))
        app.buttons["Decrease Sevam Verified"].tap()
        XCTAssertTrue(app.staticTexts["120"].waitForExistence(timeout: 5))
    }

    func testHomeSelectedDurationAndSummary() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-home-selected", "-pronto.location.completed", "YES",
                               "-pronto.location.address", "Sector 12, Gurugram, Haryana"]
        app.launch()
        let expand = app.buttons["Expand selected services"]
        XCTAssertTrue(expand.waitForExistence(timeout: 15))
        let increase = app.buttons["Increase service duration"]
        XCTAssertTrue(increase.waitForExistence(timeout: 10))
        increase.tap()
        XCTAssertTrue(app.staticTexts["120 minutes"].waitForExistence(timeout: 5))
        expand.tap()
        let close = app.buttons["Collapse selected services"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Decrease Shaadi Shine Bundle"].exists)
        close.tap()
        XCTAssertTrue(expand.waitForExistence(timeout: 5))
        expand.tap()
        app.buttons["Go to cart"].tap()
        XCTAssertTrue(app.staticTexts["Schedule your services"].waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Review Services"].waitForExistence(timeout: 10))
        close.tap()
        XCTAssertTrue(expand.waitForExistence(timeout: 5))
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-pronto.location.completed", "YES", "-pronto.location.address", "Gurugram"]
        app.launch()
        return app
    }

    private func isolateBookingStorage(_ app: XCUIApplication) {
        app.launchEnvironment["PRONTO_DEMO_TEST_SUITE"] = "pronto.test.bookings." + UUID().uuidString
    }

    func testCartScopeIncludesEverySelectedService() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-home-selected", "-pronto.location.completed", "YES",
                               "-pronto.location.address", "Gurugram"]
        app.launch()
        let cart = app.buttons["Go to cart"]
        XCTAssertTrue(cart.waitForExistence(timeout: 10))
        cart.tap()

        let about = app.buttons.containing(.staticText, identifier: "About your service").firstMatch
        for _ in 0..<8 {
            if about.exists && about.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(about.isHittable)
        XCTAssertTrue(about.staticTexts["20 inclusions, 20 exclusions"].exists)
        about.tap()

        let scope = app.scrollViews.containing(.staticText, identifier: "Our professionals will adhere to the following scope of your selected services").firstMatch
        XCTAssertTrue(scope.waitForExistence(timeout: 10))
        for text in ["Sweeping, mopping and dusting", "Floors swept and mopped before the guests arrive", "Steam clean of WC, basin and fittings"] {
            let item = scope.staticTexts[text].firstMatch
            for _ in 0..<12 {
                if item.exists && item.isHittable { break }
                scope.swipeUp()
            }
            XCTAssertTrue(item.exists && item.isHittable, "Missing cart scope: \(text)")
        }
    }

    func testHomeServiceDetails() {
        let app = launchApp()
        let shaadi = app.buttons.containing(.staticText, identifier: "Shaadi Shine Bundle").firstMatch
        XCTAssertTrue(shaadi.waitForExistence(timeout: 15))
        shaadi.tap()
        XCTAssertTrue(app.staticTexts["Select service duration"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["5 (22.3k ratings)"].exists)
        XCTAssertTrue(app.staticTexts["Included in service"].waitForExistence(timeout: 15))
    }

    func testMoneyHelpScrollsToInstructionsAndReturnsFromGiftClaim() {
        let app = launchApp()
        let wallet = app.buttons["Wallet"]
        XCTAssertTrue(wallet.waitForExistence(timeout: 10))
        wallet.tap()
        let help = app.buttons["Help"]
        XCTAssertTrue(help.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Bookings"].exists)
        help.tap()
        let balance = app.staticTexts["Wallet Balance"]
        let instructions = app.staticTexts["Using your Balance"]
        XCTAssertTrue(instructions.waitForExistence(timeout: 10))
        XCTAssertTrue(instructions.isHittable)
        XCTAssertFalse(balance.isHittable)
        let claim = app.buttons.containing(.staticText, identifier: "Claim a gift card").firstMatch
        XCTAssertTrue(claim.waitForExistence(timeout: 5))
        claim.tap()
        XCTAssertTrue(app.textFields["Enter gift card code"].waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(claim.waitForExistence(timeout: 10))
        XCTAssertTrue(instructions.isHittable)
        for _ in 0..<5 {
            if balance.isHittable { break }
            app.swipeDown()
        }
        XCTAssertTrue(balance.isHittable)
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Money"].waitForExistence(timeout: 10))
        app.buttons["Money"].tap()
        XCTAssertTrue(balance.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Bookings"].isHittable)
    }

    func testHourlyServiceDetailRatingAndDurations() {
        let app = launchApp()
        let hourly = app.buttons.containing(.staticText, identifier: "Hourly Service").firstMatch
        XCTAssertTrue(hourly.waitForExistence(timeout: 15))
        hourly.tap()
        XCTAssertTrue(app.staticTexts["4.9 (239.2k ratings)"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Add 30 minutes"].exists)
        XCTAssertTrue(app.buttons["Add 60 minutes"].exists)
        XCTAssertTrue(app.buttons["Add 90 minutes"].exists)
    }

    func testEveryCatalogServiceOpens() {
        let app = launchApp()
        let names = [
            "Hourly Service", "Sevam Verified", "Shaadi Shine Bundle",
            "Deep Clean Bathroom", "Car Surface Cleaning", "Plant Care",
            "Bathroom Cleaning", "Dusting & Wiping", "Sweeping & Mopping",
            "Utensils", "Fridge Cleaning", "Kitchen Cleaning", "Kitchen Prep",
            "Balcony", "Fan cleaning", "Ironing & Folding", "Kitchen Cabinets",
            "Complete Wardrobe", "Window", "Laundry", "Packing or Unpacking"
        ]
        for name in names {
            let card = app.buttons.containing(.staticText, identifier: name).firstMatch
            for _ in 0..<12 {
                let visibleBottom = app.frame.minY + app.frame.height * 0.72
                if card.exists && card.isHittable && card.frame.midY < visibleBottom { break }
                let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.70))
                let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.43))
                start.press(forDuration: 0.3, thenDragTo: end)
            }
            XCTAssertTrue(card.exists && card.isHittable, "Missing catalog card: \(name)")
            guard card.exists && card.isHittable else { return }
            card.tap()
            let back = app.buttons["Back"]
            guard back.waitForExistence(timeout: 8) else {
                XCTFail("Missing detail: \(name)")
                return
            }
            if name == "Sevam Verified" {
                XCTAssertTrue(app.staticTexts["Select duration of service"].waitForExistence(timeout: 10))
            } else {
                XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 10), "Missing title: \(name)")
            }
            back.tap()
        }
    }

    func testHelpChatReturnsToHelp() {
        let app = launchApp()
        let profile = app.buttons["Profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15))
        profile.tap()
        let help = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Help")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 15))
        help.tap()
        let chat = app.buttons["Chat with us"]
        XCTAssertTrue(chat.waitForExistence(timeout: 15))
        chat.tap()
        XCTAssertTrue(app.staticTexts["Sevam Support"].waitForExistence(timeout: 15))
        app.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(chat.waitForExistence(timeout: 15))
    }

    func testLocalSupportConversation() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-support-chat"]
        app.launch()
        let options = app.buttons["Support options"]
        XCTAssertTrue(options.waitForExistence(timeout: 15))
        options.tap()
        app.buttons["Start new conversation"].tap()
        let composer = app.textFields["Type your message here..."]
        XCTAssertTrue(composer.waitForExistence(timeout: 10))
        composer.tap()
        composer.typeText("How do I cancel a booking?")
        app.buttons["Send message"].tap()
        XCTAssertTrue(app.staticTexts["Open Bookings and select your demo booking. You can cancel an upcoming local booking from its details."].waitForExistence(timeout: 10))
    }

    func testCartScheduleSelection() {
        let app = launchApp()
        let card = app.buttons.containing(.staticText, identifier: "Shaadi Shine Bundle").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        let add = app.buttons["Add 90 minutes"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let cart = app.buttons.matching(identifier: "Go to cart").firstMatch
        XCTAssertTrue(cart.waitForExistence(timeout: 10))
        cart.tap()
        let schedule = app.buttons["Schedule"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 15))
        let coupons = app.buttons["See all coupons"]
        XCTAssertTrue(coupons.exists)
        coupons.tap()
        XCTAssertTrue(app.staticTexts["Apply coupon"].waitForExistence(timeout: 10))
        app.buttons["coupon-back"].tap()
        XCTAssertTrue(schedule.waitForExistence(timeout: 10))
        schedule.tap()
        XCTAssertTrue(app.staticTexts["Service start time"].waitForExistence(timeout: 10))
        let tomorrow = app.buttons["Tomorrow"]
        if tomorrow.exists { tomorrow.tap() }
        let slots = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{1,2}:[0-9]{2} (am|pm).*$"))
        XCTAssertTrue(slots.firstMatch.waitForExistence(timeout: 10))
        slots.firstMatch.tap()
        app.buttons["Confirm time"].tap()
        XCTAssertTrue(app.staticTexts["Schedule your services"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Choose a time"].exists)
        app.buttons["Back"].firstMatch.tap()
        let homeSchedule = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Schedule for")).firstMatch
        XCTAssertTrue(homeSchedule.waitForExistence(timeout: 10))
        XCTAssertFalse(homeSchedule.label.contains("Pick a slot"))
    }

    func testVerifiedConsentBeforeCart() {
        let app = launchApp()
        let card = app.buttons.containing(.staticText, identifier: "Sevam Verified").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        let duration = app.buttons.containing(.staticText, identifier: "30 mins").firstMatch
        XCTAssertTrue(duration.waitForExistence(timeout: 15))
        duration.tap()
        app.buttons["Book Sevam Verified"].tap()
        XCTAssertTrue(app.staticTexts["Sevam Verified Terms and Conditions"].waitForExistence(timeout: 10))
        let confirm = app.buttons["Confirm & Allow Recording"]
        XCTAssertFalse(confirm.isEnabled)
        let consent = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "I consent to this recording")).firstMatch
        XCTAssertTrue(consent.exists)
        consent.tap()
        XCTAssertTrue(confirm.isEnabled)
        let terms = app.buttons["verified-terms-link"]
        XCTAssertTrue(terms.exists)
        terms.tap()
        XCTAssertTrue(app.staticTexts["Terms of services"].waitForExistence(timeout: 10))
        app.buttons["verified-terms-back"].tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 10))
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Schedule your services"].waitForExistence(timeout: 15))
    }

    func testVerifiedTermsReturnToCartConsent() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview-verified-consent", "-pronto.location.completed", "YES"]
        app.launch()
        let confirm = app.buttons["Confirm & Allow Recording"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 15))
        let consent = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "I consent to this recording")).firstMatch
        consent.tap()
        app.buttons["verified-terms-link"].tap()
        XCTAssertTrue(app.staticTexts["Terms of services"].waitForExistence(timeout: 10))
        app.buttons["verified-terms-back"].tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 10))
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Schedule your services"].waitForExistence(timeout: 10))
    }

    func testVerifiedDemoBookingStatusAndCancellation() throws {
        let app = XCUIApplication()
        isolateBookingStorage(app)
        let address = """
        [{"id":"00000000-0000-0000-0000-000000000001","location":{"title":"Gurugram","subtitle":"Haryana, India","latitude":28.4595,"longitude":77.0266},"flat":"101","complete":"Test Building","street":"","label":"Home","receiverName":"Test User","phone":"9999999999"}]
        """
        app.launchArguments = ["-pronto.location.completed", "YES",
                               "-pronto.location.address", "101, Test Building, Gurugram, Haryana, India",
                               "-pronto.addressDetails", String(decoding: try JSONEncoder().encode(address), as: UTF8.self)]
        app.launch()
        let verified = app.buttons.containing(.staticText, identifier: "Sevam Verified").firstMatch
        XCTAssertTrue(verified.waitForExistence(timeout: 15))
        verified.tap()
        let duration = app.buttons.containing(.staticText, identifier: "30 mins").firstMatch
        XCTAssertTrue(duration.waitForExistence(timeout: 15))
        duration.tap()
        app.buttons["Book Sevam Verified"].tap()
        let consent = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "I consent to this recording")).firstMatch
        XCTAssertTrue(consent.waitForExistence(timeout: 10))
        consent.tap()
        app.buttons["Confirm & Allow Recording"].tap()
        XCTAssertTrue(app.staticTexts["Schedule your services"].waitForExistence(timeout: 15))
        let proceed = app.buttons["Continue"]
        XCTAssertTrue(proceed.waitForExistence(timeout: 15))
        XCTAssertTrue(proceed.isHittable)
        let cartScreenshot = XCTAttachment(screenshot: app.screenshot())
        cartScreenshot.name = "Sevam Verified cart"
        cartScreenshot.lifetime = .keepAlways
        add(cartScreenshot)
        proceed.tap()
        let save = app.buttons["Save demo booking"]
        XCTAssertTrue(save.waitForExistence(timeout: 15))
        save.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Demo booking", "Sevam Verified")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        XCTAssertTrue(app.staticTexts["Getting things ready"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Demo only. No professional has been assigned and no recording has started."].exists)
        XCTAssertTrue(app.buttons["Booking options"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Verified demo booking status"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let cancel = app.buttons["Cancel demo booking"]
        for _ in 0..<4 {
            if cancel.exists && cancel.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(cancel.isHittable)
        cancel.tap()
        let previous = app.buttons["Previous"]
        XCTAssertTrue(previous.waitForExistence(timeout: 10))
        previous.tap()
        XCTAssertTrue(app.staticTexts["Cancelled"].waitForExistence(timeout: 10))
    }

    func testDeviceLocalBookingAndCancellation() throws {
        let app = XCUIApplication()
        isolateBookingStorage(app)
        let address = """
        [{"id":"00000000-0000-0000-0000-000000000001","location":{"title":"Gurugram","subtitle":"Haryana, India","latitude":28.4595,"longitude":77.0266},"flat":"101","complete":"Test Building","street":"","label":"Home","receiverName":"Test User","phone":"9999999999"}]
        """
        // UserDefaults parses command-line values as property lists. Quote the
        // JSON so it remains a string in the argument domain.
        let quotedAddress = String(decoding: try JSONEncoder().encode(address), as: UTF8.self)
        app.launchArguments = ["-pronto.location.completed", "YES",
                               "-pronto.location.address", "101, Test Building, Gurugram, Haryana, India",
                               "-pronto.addressDetails", quotedAddress]
        app.launch()
        let card = app.buttons.containing(.staticText, identifier: "Shaadi Shine Bundle").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        app.buttons["Add 90 minutes"].tap()
        let cart = app.buttons.matching(identifier: "Go to cart").firstMatch
        XCTAssertTrue(cart.waitForExistence(timeout: 10))
        cart.tap()
        let proceed = app.buttons["Continue"]
        XCTAssertTrue(proceed.waitForExistence(timeout: 15))
        proceed.tap()
        let save = app.buttons["Save demo booking"]
        XCTAssertTrue(save.waitForExistence(timeout: 15))
        save.tap()
        let booking = app.buttons.containing(.staticText, identifier: "Demo booking").firstMatch
        XCTAssertTrue(booking.waitForExistence(timeout: 15))
        booking.tap()
        let cancel = app.buttons["Cancel demo booking"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        cancel.tap()
        let previous = app.buttons["Previous"]
        XCTAssertTrue(previous.waitForExistence(timeout: 10))
        previous.tap()
        XCTAssertTrue(app.staticTexts["Cancelled"].waitForExistence(timeout: 10))
    }

    func testRecurringDemoVisitSchedule() throws {
        let app = XCUIApplication()
        isolateBookingStorage(app)
        let address = """
        [{"id":"00000000-0000-0000-0000-000000000001","location":{"title":"Gurugram","subtitle":"Haryana, India","latitude":28.4595,"longitude":77.0266},"flat":"101","complete":"Test Building","street":"","label":"Home","receiverName":"Test User","phone":"9999999999"}]
        """
        app.launchArguments = ["-pronto.location.completed", "YES",
                               "-pronto.location.address", "101, Test Building, Gurugram, Haryana, India",
                               "-pronto.addressDetails", String(decoding: try JSONEncoder().encode(address), as: UTF8.self)]
        app.launch()
        let card = app.buttons.containing(.staticText, identifier: "Shaadi Shine Bundle").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        let add = app.buttons["Add 90 minutes"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        for _ in 0..<3 {
            if app.buttons["Remove 90 minutes"].exists { break }
            if add.isHittable { add.tap() }
            if app.buttons["Remove 90 minutes"].waitForExistence(timeout: 3) { break }
        }
        XCTAssertTrue(app.buttons["Remove 90 minutes"].exists)
        let cart = app.buttons.matching(identifier: "Go to cart").firstMatch
        XCTAssertTrue(cart.waitForExistence(timeout: 10))
        cart.tap()
        let recurring = app.buttons["Recurring booking"]
        for _ in 0..<8 {
            if recurring.exists && recurring.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(recurring.waitForExistence(timeout: 10))
        recurring.tap()
        let proceed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Continue")).firstMatch
        XCTAssertTrue(proceed.waitForExistence(timeout: 10))
        proceed.tap()
        XCTAssertTrue(app.staticTexts["Daily · 30 visits"].waitForExistence(timeout: 10))
        app.buttons["Save demo booking"].tap()
        let booking = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@ AND label CONTAINS %@", "Demo booking", "Shaadi Shine Bundle", "Daily · 30 visits")).firstMatch
        XCTAssertTrue(booking.waitForExistence(timeout: 15))
        booking.tap()
        let schedule = app.buttons["Visit schedule"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 10))
        schedule.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1. ")).firstMatch.waitForExistence(timeout: 10))
    }

    func testLocalBackendHistoryAndCancellation() throws {
        guard ProcessInfo.processInfo.environment["PRONTO_RUN_LOCAL_API_UI_TEST"] == "1" else {
            throw XCTSkip("Requires the isolated local API fixture on port 18945.")
        }
        let app = XCUIApplication()
        app.launchArguments = ["--preview-cart", "-pronto.location.completed", "YES"]
        app.launchEnvironment["PRONTO_API_BASE_URL"] = "http://127.0.0.1:18945"
        app.launchEnvironment["PRONTO_LOCAL_BOOKING_TEST"] = "1"
        app.launch()
        let entry = app.buttons["Local booking test"]
        for _ in 0..<6 {
            if entry.exists && entry.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(entry.waitForExistence(timeout: 15))
        entry.tap()
        let booking = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Booking 1")).firstMatch
        XCTAssertTrue(booking.waitForExistence(timeout: 15))
        booking.tap()
        let cancel = app.buttons["Cancel local booking"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        cancel.tap()
        XCTAssertTrue(app.staticTexts["Status, Cancelled"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Booking 1, Cancelled"].waitForExistence(timeout: 10))
        app.buttons["Create another test booking"].tap()
        let stepper = app.steppers["local-visit-count"]
        XCTAssertTrue(stepper.waitForExistence(timeout: 10))
        stepper.buttons["local-visit-count-Increment"].tap()
        let time = app.buttons["local-visit-time"]
        XCTAssertTrue(time.waitForExistence(timeout: 10))
        time.tap()
        app.buttons["12:30 pm"].firstMatch.tap()
        app.buttons["Create local booking"].tap()
        let visit = app.buttons["Visit 2 · #3, Local pending"]
        XCTAssertTrue(visit.waitForExistence(timeout: 10))
        visit.tap()
        app.buttons["Cancel local booking"].tap()
        XCTAssertTrue(app.buttons["Visit 2 · #3, Cancelled"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Visit 1 · #2, Local pending"].exists)
    }

    func testCustomTipIsIncludedInCheckout() throws {
        let address = """
        [{"id":"00000000-0000-0000-0000-000000000001","location":{"title":"Gurugram","subtitle":"Haryana, India","latitude":28.4595,"longitude":77.0266},"flat":"101","complete":"Test Building","street":"","label":"Home","receiverName":"Test User","phone":"9999999999"}]
        """
        let app = XCUIApplication()
        isolateBookingStorage(app)
        app.launchArguments = ["--preview-cart", "-pronto.location.completed", "YES",
                               "-pronto.location.address", "101, Test Building, Gurugram, Haryana, India",
                               "-pronto.addressDetails", String(decoding: try JSONEncoder().encode(address), as: UTF8.self)]
        app.launch()
        let other = app.buttons["Other"]
        for _ in 0..<5 {
            if other.exists && other.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(other.waitForExistence(timeout: 15))
        other.tap()
        let alert = app.alerts["Add a tip"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        let amount = alert.textFields["Amount in ₹"]
        amount.tap()
        amount.typeText("75")
        alert.buttons["Apply"].tap()
        XCTAssertTrue(app.staticTexts["₹75"].waitForExistence(timeout: 10))
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["₹137.75"].waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap()
        let remember = app.switches["Add this tip to my future bookings"]
        for _ in 0..<5 {
            if remember.exists && remember.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(remember.isHittable)
        if remember.value as? String == "0" { remember.tap() }
        app.terminate()
        app.launch()
        for _ in 0..<5 {
            if remember.exists && remember.isHittable { break }
            app.swipeUp()
        }
        XCTAssertEqual(remember.value as? String, "1")
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["₹137.75"].waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap()
        let reset = app.buttons["Reset"]
        for _ in 0..<5 {
            if reset.exists && reset.isHittable { break }
            app.swipeUp()
        }
        reset.tap()
    }
}
