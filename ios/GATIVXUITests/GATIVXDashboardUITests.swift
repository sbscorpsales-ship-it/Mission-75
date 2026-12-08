import XCTest

final class GATIVXDashboardUITests: XCTestCase {
    /// Use short deterministic drags so lazy dashboard sections are not skipped
    /// by a full-screen swipe before XCTest can query their accessibility nodes.
    private func scrollTowardBottom(_ scrollView: XCUIElement) {
        let start = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76))
        let end = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.64))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func scrollTowardTop(_ scrollView: XCUIElement) {
        let start = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.34))
        let end = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func launchFreshGuestApp(_ app: XCUIApplication) {
        // Reset the persisted guest choice through a one-shot test environment flag.
        // A UserDefaults launch-argument override would also block the guest button
        // from changing the value to true during the test.
        app.launchEnvironment["GATIVX_UI_TEST_RESET_LOCAL_MODE"] = "1"
        app.launchEnvironment["GATIVX_UI_TEST_SKIP_ONBOARDING"] = "1"
        app.launch()
    }

    private func tabButton(_ app: XCUIApplication, label: String) -> XCUIElement {
        // Scope tab lookups to the tab bar. Searching every app button forces
        // XCTest to snapshot large off-screen dashboard and sheet hierarchies.
        app.tabBars.buttons["gativx-tab-\(label.lowercased())"]
    }

    func testLaunchSplashShowsTheExactApprovedLogoArtwork() {
        let app = XCUIApplication()
        app.launchArguments.append("-ui-testing")
        app.launchEnvironment["GATIVX_UI_TEST_SHOW_SPLASH"] = "1"
        app.launch()

        let logo = app.images["gativx-splash-approved-logo"]
        XCTAssertTrue(logo.waitForExistence(timeout: 5),
                      "The launch splash must show the exact approved GATIVX logo asset.")
        XCTAssertTrue(app.staticTexts["gativx-splash-loading-status"].waitForExistence(timeout: 5),
                      "The launch splash must expose its loading status to accessibility.")
    }

    func testFirstLaunchOnboardingLeadsToExistingLoginFlow() {
        let app = XCUIApplication()
        app.launchEnvironment["GATIVX_UI_TEST_RESET_ONBOARDING"] = "1"
        app.launch()
        let heading = app.staticTexts["gativx-onboarding-heading"]
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
        XCTAssertTrue(app.images["gativx-onboarding-logo"].exists)
        XCTAssertTrue(app.staticTexts["gativx-onboarding-acronym"].exists)
        XCTAssertTrue(app.staticTexts["gativx-onboarding-brand"].exists)
        app.buttons["gativx-onboarding-get-started"].tap()
        XCTAssertTrue(app.staticTexts["WELCOME BACK TO GATIVX"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["gativx-email-field"].exists)
        XCTAssertTrue(app.secureTextFields["gativx-password-field"].exists)
    }

    func testGuestTesterCanEnterWithoutEmailOrPhoneAndSeesFreshProfileFields() {
        let app = XCUIApplication()
        launchFreshGuestApp(app)

        let guestEntry = app.buttons["gativx-guest-tester-entry"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10),
                      "A guest tester entry must be available without creating another account.")
        guestEntry.tap()

        let profileHeading = app.staticTexts["YOUR GATIVX PROFILE"]
        XCTAssertTrue(profileHeading.waitForExistence(timeout: 10),
                      "A new guest must complete the same starting profile as a new member.")
        let name = app.textFields["gativx-profile-setup-name"]
        let height = app.textFields["gativx-profile-setup-height"]
        let weight = app.textFields["gativx-profile-setup-weight"]
        XCTAssertTrue(name.exists)
        name.tap()
        XCTAssertTrue(waitForKeyboardFocus(name), "The name field must own keyboard focus before text entry.")
        name.typeText("GATIVX Test Member")
        let profileKeyboardNext = app.buttons["gativx-profile-setup-keyboard-next"]
        XCTAssertTrue(profileKeyboardNext.waitForExistence(timeout: 5),
                      "The profile keyboard must expose a deterministic Next action.")
        profileKeyboardNext.tap()
        XCTAssertTrue(waitForKeyboard(app), "The height editor must present its numeric keyboard after Next.")
        height.typeText("170")
        XCTAssertTrue((height.value as? String)?.contains("170") == true,
                      "Typing after Next must update the height field, not the previous field.")
        profileKeyboardNext.tap()
        XCTAssertTrue(waitForKeyboard(app), "The weight editor must present its numeric keyboard after Next.")
        weight.typeText("70")
        XCTAssertTrue((weight.value as? String)?.contains("70") == true,
                      "Typing after Next must update the weight field, not the previous field.")
        let profileKeyboardDone = app.buttons["gativx-profile-setup-keyboard-done"]
        XCTAssertTrue(profileKeyboardDone.waitForExistence(timeout: 5),
                      "The profile setup numeric keyboard must expose a deterministic Done action.")
        profileKeyboardDone.tap()
        let profileKeyboard = app.keyboards.firstMatch
        let profileKeyboardDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: profileKeyboard
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [profileKeyboardDismissed], timeout: 5),
            .completed,
            "The profile keyboard must be dismissed before committing the starting profile."
        )
        let saveProfile = app.buttons["gativx-profile-setup-save"]
        XCTAssertTrue(saveProfile.waitForExistence(timeout: 5))
        let saveEnabled = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isEnabled == true"),
            object: saveProfile
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [saveEnabled], timeout: 5),
            .completed,
            "Valid name, height and weight must update validation and enable profile completion."
        )
        saveProfile.tap()
        XCTAssertTrue(app.descendants(matching: .any)["gativx-home-dashboard"].waitForExistence(timeout: 10),
                      "Guest tester must reach the dashboard only after saving the starting profile.")
        app.tabBars.buttons["gativx-tab-profile"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["gativx-guest-tester-active"].waitForExistence(timeout: 5),
                      "Profile must clearly identify the isolated guest tester session.")
        XCTAssertTrue(app.textFields["gativx-profile-name"].exists)
        XCTAssertTrue(app.textFields["gativx-profile-date-of-birth"].exists)
        XCTAssertTrue(app.textFields["gativx-profile-height"].exists)
        XCTAssertTrue(app.textFields["gativx-profile-weight"].exists)
        XCTAssertTrue(app.textFields["gativx-profile-target-weight"].exists)
        XCTAssertTrue(app.buttons["gativx-guest-tester-exit"].exists)
    }

    func testSlideOutModuleMenuNavigatesToActivity() {
        let app = XCUIApplication()
        launchFreshGuestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let menuButton = app.buttons["gativx-header-menu"]
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        menuButton.tap()

        let activityItem = app.buttons["gativx-menu-activity"]
        XCTAssertTrue(activityItem.waitForExistence(timeout: 5),
                      "The hidden module drawer must expose Activity as a separate destination.")
        activityItem.tap()
        XCTAssertTrue(app.scrollViews["gativx-activity-screen"].waitForExistence(timeout: 10),
                      "Choosing Activity from the drawer must close the drawer and show the Activity screen.")
    }

    func testDashboardSectionsMetricsAndPrimaryNavigation() {
        let app = XCUIApplication()
        launchFreshGuestApp(app)

        XCTAssertTrue(app.staticTexts["WELCOME BACK TO GATIVX"].waitForExistence(timeout: 10),
                      "Returning members must see existing-account sign-in first; registration must never be the default.")
        XCTAssertTrue(app.images["gativx-welcome-logo"].exists,
                      "First launch must display the original GATIVX logo.")
        XCTAssertTrue(app.staticTexts["gativx-welcome-acronym"].exists,
                      "Welcome must show the complete GATIVX acronym in one compact line.")
        XCTAssertTrue(app.staticTexts["gativx-welcome-brand"].exists,
                      "Welcome must show Param IT Solutions, Belgaum directly below the acronym.")
        XCTAssertTrue(app.textFields["gativx-email-field"].exists)
        XCTAssertTrue(app.secureTextFields["gativx-password-field"].exists)
        let authModeToggle = app.buttons["gativx-auth-mode-toggle"]
        XCTAssertTrue(authModeToggle.exists)
        let forgotPassword = app.buttons["gativx-forgot-password"]
        XCTAssertTrue(forgotPassword.waitForExistence(timeout: 5),
                      "Existing members must be able to start password recovery without creating another account.")
        authModeToggle.tap()
        XCTAssertTrue(app.staticTexts["CREATE YOUR GATIVX ACCOUNT"].waitForExistence(timeout: 5))
        let mobileField = app.textFields["gativx-mobile-field"]
        XCTAssertTrue(mobileField.waitForExistence(timeout: 5),
                      "The mobile field must appear after switching to the new-account flow.")
        XCTAssertTrue(app.textFields["gativx-email-field"].exists,
                      "The new-account flow must retain the email field alongside mobile number.")
        XCTAssertTrue(app.secureTextFields["gativx-password-field"].exists,
                      "The new-account flow must retain password setup.")
        authModeToggle.tap()
        XCTAssertTrue(app.staticTexts["WELCOME BACK TO GATIVX"].exists)
        XCTAssertFalse(app.buttons["gativx-connect-apple-health"].exists,
                       "Free sideload build must not expose an Apple Health control without its entitlement.")
        let motionEnable = app.buttons["gativx-enable-motion-tracking"]
        XCTAssertTrue(motionEnable.exists,
                      "Welcome must offer explicit Motion & Fitness permission setup.")
        // The welcome content is taller than an iPhone viewport. Scroll it into
        // the visible hit-test region before tapping so XCTest does not rely on
        // an off-screen coordinate or its retry-based auto-scroll behaviour.
        let welcomeScrollView = app.scrollViews.firstMatch
        XCTAssertTrue(welcomeScrollView.waitForExistence(timeout: 5))
        for _ in 0..<5 where !motionEnable.isHittable {
            scrollTowardBottom(welcomeScrollView)
        }
        XCTAssertTrue(motionEnable.isHittable,
                      "Motion & Fitness must be brought into the visible welcome-screen viewport before tapping.")
        motionEnable.tap()
        // A clean simulator may show the system permission alert. Accept it when
        // available, then verify GATIVX remains alive on the welcome screen.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allowMotion = springboard.alerts.buttons["Allow"]
        if allowMotion.waitForExistence(timeout: 2) {
            allowMotion.tap()
        }
        XCTAssertTrue(app.staticTexts["WELCOME BACK TO GATIVX"].waitForExistence(timeout: 5),
                      "GATIVX must remain alive and accessible on the welcome screen after Motion & Fitness is enabled.")
        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.exists, "Local-only access must be an explicit choice.")
        guestEntry.tap()

        let dashboard = app.descendants(matching: .any)["gativx-home-dashboard"].firstMatch
        XCTAssertTrue(dashboard.waitForExistence(timeout: 10), "The Home dashboard should appear after an explicit entry choice.")
        let appWindow = app.windows.firstMatch
        XCTAssertTrue(appWindow.waitForExistence(timeout: 5), "The app window must be measurable for device-bound layout checks.")

        // Compare the app window with the simulator's actual display bounds.
        // Measuring the dashboard only against app.windows can give a false pass
        // if the app itself is running in a smaller/letterboxed compatibility window.
        // XCUIScreen exposes the physical screen through screenshots, not a bounds property.
        // UIImage.size is reported in logical points, matching XCUIElement.frame coordinates.
        let screenSize = XCUIScreen.main.screenshot().image.size
        XCTAssertGreaterThan(screenSize.height, 700,
                             "The UI test must run on a modern iPhone-sized display, not a legacy 320x480 canvas.")
        XCTAssertGreaterThan(screenSize.width, 350,
                             "The UI test must use a modern iPhone-width display.")
        XCTAssertGreaterThanOrEqual(appWindow.frame.width, screenSize.width * 0.98,
                                    "The app window must use the full physical display width.")
        XCTAssertGreaterThanOrEqual(appWindow.frame.height, screenSize.height * 0.98,
                                    "The app window must use the full physical display height.")
        XCTAssertLessThanOrEqual(abs(appWindow.frame.minX), 1,
                                 "The app window must not be horizontally inset inside the device display.")
        XCTAssertLessThanOrEqual(abs(appWindow.frame.minY), 1,
                                 "The app window must start at the device display origin.")

        // On current iOS simulator runtimes, the status bar can be rendered by
        // SpringBoard without appearing in the app's XCTest accessibility tree.
        // Measure the app's real full-screen window above, then use the dashboard
        // container and tab bar as app-owned geometry anchors instead of requiring
        // an accessibility StatusBar element that may not exist.
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        let dashboardTopInset = dashboard.frame.minY - appWindow.frame.minY
        XCTAssertGreaterThanOrEqual(dashboardTopInset, -1,
                                    "The dashboard must not begin above the app window.")
        XCTAssertLessThanOrEqual(dashboardTopInset, 64,
                                 "The dashboard must begin near the top safe area, without a large letterbox.")
        let usableHeight = tabBar.frame.minY - dashboard.frame.minY
        XCTAssertGreaterThan(usableHeight, 500,
                             "The usable iPhone content area must not collapse to a short compatibility window.")
        XCTAssertGreaterThanOrEqual(dashboard.frame.maxY, tabBar.frame.minY - 2,
                                    "The dashboard must extend to the bottom navigation area.")
        XCTAssertGreaterThanOrEqual(dashboard.frame.height, usableHeight * 0.95,
                                    "The dashboard must fill the usable iPhone area between its top safe area and tab bar.")

        let dashboardHeader = app.descendants(matching: .any)["gativx-dashboard-header"].firstMatch
        XCTAssertTrue(dashboardHeader.exists, "The dashboard header must expose a measurable layout container.")
        XCTAssertGreaterThan(dashboardHeader.frame.width, appWindow.frame.width * 0.9,
                             "The header must use the available device width instead of expanding beyond it.")
        XCTAssertLessThanOrEqual(dashboardHeader.frame.maxX, appWindow.frame.maxX + 1,
                                 "The header must not be clipped off the right edge.")
        let notificationControl = app.buttons["gativx-header-notifications"]
        let profileControl = app.buttons["gativx-header-profile"]
        XCTAssertTrue(notificationControl.exists, "The notification control must remain visible in the header.")
        XCTAssertTrue(profileControl.exists, "The member profile control must remain visible in the header.")
        XCTAssertGreaterThanOrEqual(notificationControl.frame.minX, appWindow.frame.minX - 1)
        XCTAssertLessThanOrEqual(notificationControl.frame.maxX, appWindow.frame.maxX + 1)
        XCTAssertGreaterThanOrEqual(profileControl.frame.minX, appWindow.frame.minX - 1)
        XCTAssertLessThanOrEqual(profileControl.frame.maxX, appWindow.frame.maxX - 6,
                                 "The member profile control must retain a visible trailing inset.")

        let homeTab = tabButton(app, label: "Home")
        XCTAssertTrue(homeTab.waitForExistence(timeout: 5))
        XCTAssertTrue(app.scrollViews["gativx-home-dashboard"].waitForExistence(timeout: 10), "Member entry must render Home.")

        let dashboardIdentity = app.staticTexts["gativx-dashboard-member-identity"]
        XCTAssertTrue(dashboardIdentity.exists)
        XCTAssertEqual(dashboardIdentity.label, "LOCAL-ONLY MEMBER",
                       "A guest dashboard must clearly identify its local-only account state.")

        let stepCounterCard = app.descendants(matching: .any)["gativx-daily-step-counter"].firstMatch
        XCTAssertTrue(stepCounterCard.waitForExistence(timeout: 5),
                      "Home must render the daily Steps counter card.")
        let stepsRing = stepCounterCard.descendants(matching: .any)["gativx-ring-steps"].firstMatch
        XCTAssertTrue(stepsRing.waitForExistence(timeout: 5),
                      "The Steps ring must remain independently accessible inside its dashboard card.")
        XCTAssertEqual(stepsRing.label, "Today's steps")
        XCTAssertFalse(stepsRing.value as? String == nil,
                       "The Steps ring must expose an explicit measured or unavailable state.")

        let calorieRing = app.descendants(matching: .any)["gativx-ring-active-calories"].firstMatch
        XCTAssertTrue(calorieRing.waitForExistence(timeout: 5),
                      "Home must render the Active Calories progress ring.")
        XCTAssertEqual(calorieRing.label, "Active Calories progress")
        XCTAssertGreaterThan(calorieRing.frame.width, appWindow.frame.width * 0.34,
                             "The calorie ring card must retain enough width for a single-line value and percentage.")
        XCTAssertLessThanOrEqual(calorieRing.frame.maxX, appWindow.frame.maxX + 1,
                                 "The calorie ring card must remain inside the iPhone display.")
        let heartPointsRing = app.descendants(matching: .any)["gativx-ring-heart-points"].firstMatch
        XCTAssertTrue(heartPointsRing.waitForExistence(timeout: 5),
                      "Home must render the Heart Points progress ring.")
        XCTAssertEqual(heartPointsRing.label, "Heart Points progress")
        XCTAssertGreaterThan(heartPointsRing.frame.width, appWindow.frame.width * 0.34,
                             "The Heart Points card must retain enough width for its value and percentage.")
        XCTAssertLessThanOrEqual(heartPointsRing.frame.maxX, appWindow.frame.maxX + 1,
                                 "The Heart Points card must remain inside the iPhone display.")

        // The mission card follows the hero, step counter and meters, so it can
        // begin below the initial fold on a phone-sized display. Check its real
        // layout after scrolling it fully into the visible dashboard viewport;
        // isHittable alone only means that some part of a card intersects the viewport.
        let missionCard = app.descendants(matching: .any)["gativx-todays-mission"].firstMatch
        XCTAssertTrue(missionCard.waitForExistence(timeout: 5), "Today's mission must render as a real dashboard card.")
        XCTAssertGreaterThan(missionCard.frame.width, appWindow.frame.width * 0.82,
                             "Today's mission card must use the available dashboard width.")
        XCTAssertGreaterThan(missionCard.frame.height, 90,
                             "Today's mission card must retain enough height for readable content.")

        let approvedLabels = [
            "TODAY'S STEPS",
            "TODAY'S MISSION",
            "TODAY'S ACTIVITY",
            "ACTIVITY TRACKER",
            "START WALK",
            "GATI GURU",
            "MY JOURNEY",
            "GUIDED WELLNESS"
        ]
        for label in approvedLabels {
            XCTAssertTrue(app.staticTexts[label].firstMatch.exists, "Missing approved dashboard content: \(label)")
        }

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "GATIVX-Home-Dashboard"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        let scrollView = app.scrollViews["gativx-home-dashboard"]
        XCTAssertTrue(scrollView.waitForExistence(timeout: 5))

        var missionScrollAttempts = 0
        while missionCard.frame.maxY > tabBar.frame.minY + 1 && missionScrollAttempts < 20 {
            scrollTowardBottom(scrollView)
            missionScrollAttempts += 1
        }
        XCTAssertTrue(missionCard.isHittable, "Today's mission card must be reachable by scrolling.")
        XCTAssertGreaterThanOrEqual(missionCard.frame.minY, scrollView.frame.minY - 1,
                                    "Today's mission card must remain inside the scrollable dashboard viewport.")
        XCTAssertLessThanOrEqual(missionCard.frame.maxY, tabBar.frame.minY + 1,
                                 "Today's mission card must be fully visible above bottom navigation when scrolled into view.")

        let missionScreenshot = XCTAttachment(screenshot: app.screenshot())
        missionScreenshot.name = "GATIVX-Home-Dashboard-Mission-Visible"
        missionScreenshot.lifetime = .keepAlways
        add(missionScreenshot)

        // The metrics are in a LazyVGrid. Advance in short increments and query
        // after every drag, rather than allowing a full-screen swipe to skip a row.
        let distanceMetric = app.descendants(matching: .any)["gativx-metric-distance"].firstMatch
        let activeTimeMetric = app.descendants(matching: .any)["gativx-metric-active-time"].firstMatch
        for _ in 0..<20 {
            if distanceMetric.exists && activeTimeMetric.exists { break }
            scrollTowardBottom(scrollView)
        }
        XCTAssertTrue(distanceMetric.waitForExistence(timeout: 2), "Missing approved dashboard metric: distance")
        XCTAssertTrue(activeTimeMetric.waitForExistence(timeout: 2), "Missing approved dashboard metric: active time")

        let caloriesMetric = app.descendants(matching: .any)["gativx-metric-calories"].firstMatch
        let floorsAscendedMetric = app.descendants(matching: .any)["gativx-metric-floors-ascended"].firstMatch
        for _ in 0..<20 {
            if caloriesMetric.exists && floorsAscendedMetric.exists { break }
            scrollTowardBottom(scrollView)
        }
        XCTAssertTrue(caloriesMetric.waitForExistence(timeout: 2), "Missing approved dashboard metric: calories")
        XCTAssertTrue(floorsAscendedMetric.waitForExistence(timeout: 2), "Missing approved dashboard metric: average heart rate")

        let notifications = app.buttons["Daily summary"]
        XCTAssertTrue(notifications.waitForExistence(timeout: 5))
        for _ in 0..<20 where !notifications.isHittable {
            scrollTowardTop(scrollView)
        }
        XCTAssertTrue(notifications.isHittable, "The dashboard header should remain reachable after scrolling.")
        notifications.tap()
        XCTAssertTrue(app.staticTexts["Today's movement summary"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-daily-summary"].exists)
        app.buttons["Done"].tap()

        let guruEntry = app.buttons["gativx-guru-entry"]
        XCTAssertTrue(guruEntry.waitForExistence(timeout: 5))
        for _ in 0..<20 where !guruEntry.isHittable {
            scrollTowardBottom(scrollView)
        }
        XCTAssertTrue(guruEntry.isHittable, "The GATIVX Guru entry should remain reachable from Home.")
        guruEntry.tap()
        XCTAssertTrue(app.staticTexts["YOUR GOAL JOURNEY"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-journey-duration"].exists)
        XCTAssertTrue(app.staticTexts["ONE PRACTICAL NEXT ACTION"].exists)
        XCTAssertTrue(app.staticTexts["TODAY'S PERSONAL PLAN"].exists)
        XCTAssertTrue(app.textFields["gativx-guru-current-concern"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["gativx-guru-diet-preference"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["gativx-guru-fitness-level"].exists)

        let guruScrollView = app.scrollViews["gativx-guru-screen-sheet"]
        XCTAssertTrue(guruScrollView.waitForExistence(timeout: 5),
                      "The Guru sheet must expose its own identified scroll container.")
        let goalField = app.textFields["gativx-guru-goal-sheet"].firstMatch
        XCTAssertTrue(goalField.waitForExistence(timeout: 5))
        // The intro card sits above the goal form on a phone-sized sheet. Scroll
        // the Guru form itself until the first input is inside the visible viewport.
        for _ in 0..<12 where !goalField.isHittable {
            scrollTowardBottom(guruScrollView)
        }
        XCTAssertTrue(goalField.isHittable, "The Guru goal field must be scrolled into view before editing.")
        goalField.tap()
        // SwiftUI sheet TextFields can omit hasKeyboardFocus from XCTest's
        // accessibility snapshot. Prove activation by keyboard presentation
        // and by verifying that the intended field receives the typed value.
        guard waitForKeyboard(app) else {
            XCTFail("Tapping the Guru goal field must open text input.")
            return
        }
        goalField.typeText("Walk consistently")
        let enteredGoal = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", "Walk consistently"),
            object: goalField
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [enteredGoal], timeout: 5),
            .completed,
            "The Guru goal editor must accept and retain typed text."
        )

        // Dismiss the multiline goal editor using the visible Done action in the goal header.
        let keyboardDone = app.buttons["gativx-guru-keyboard-done"]
        XCTAssertTrue(keyboardDone.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboardDone.isHittable, "The Guru Done action must remain visible while the keyboard is open.")
        keyboardDone.tap()
        let keyboard = app.keyboards.firstMatch
        let keyboardDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: keyboard
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [keyboardDismissed], timeout: 10),
            .completed,
            "The Guru Done action must dismiss the keyboard before journey navigation."
        )

        let durationPicker = app.segmentedControls["gativx-journey-duration"]
        XCTAssertTrue(durationPicker.waitForExistence(timeout: 5))
        let oneEightyDays = durationPicker.buttons["180 days"]
        XCTAssertTrue(oneEightyDays.waitForExistence(timeout: 5))
        oneEightyDays.tap() // XCTest scrolls the control into view if required.

        let startJourney = app.buttons["gativx-start-journey"]
        XCTAssertTrue(startJourney.waitForExistence(timeout: 5))
        // The journey card is below the goal editor and can be outside the
        // Guru sheet viewport after the keyboard closes. Scroll the sheet
        // deliberately until the action is visible and hittable before tapping.
        for _ in 0..<20 where !startJourney.isHittable {
            scrollTowardBottom(guruScrollView)
        }
        XCTAssertTrue(startJourney.isHittable,
                      "The Start journey action must be visible in the Guru sheet before tapping.")
        startJourney.tap()
        XCTAssertTrue(app.staticTexts["DAY 1 OF 180"].waitForExistence(timeout: 5))
        durationPicker.buttons["30 days"].tap()

        XCTAssertTrue(app.staticTexts["DAY 1 OF 180"].exists, "Changing the next selection must not change the active 180-day journey.")
        XCTAssertFalse(app.staticTexts["DAY 1 OF 30"].exists)
        app.buttons["gativx-guru-close"].tap()

        // The Home mission banner must reflect the member's own Guru wording,
        // not a hard-coded 75 kg target or a system-generated weight objective.
        homeTab.tap()
        let missionBanner = app.descendants(matching: .any)["gativx-member-mission-banner"].firstMatch
        XCTAssertTrue(missionBanner.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["gativx-member-mission-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["gativx-member-mission-title"].label, "Walk consistently")
        let brandSignature = app.descendants(matching: .any)["gativx-brand-signature"].firstMatch
        XCTAssertTrue(brandSignature.exists,
                      "Home must show the single-line GATIVX acronym and Param IT Solutions, Belgaum brand signature.")
        XCTAssertTrue(brandSignature.label.contains("GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL"))
        XCTAssertTrue(brandSignature.label.contains("Param IT Solutions"))

        // A tab bar button can remain queryable behind a sheet while its
        // dismissal animation is still running. Never tap through the modal:
        // wait until Guru has actually left the accessibility hierarchy first.
        let guruCloseButton = app.buttons["gativx-guru-close"]
        let guruSheetDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: guruCloseButton
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [guruSheetDismissed], timeout: 10),
            .completed,
            "Closing Guru must finish dismissing its sheet before switching tabs."
        )
        XCTAssertFalse(guruCloseButton.exists, "The Guru sheet must be gone before Activity navigation.")

        // The toolbar button can leave the accessibility tree before SwiftUI has
        // completed removing the sheet's scroll view and restoring the underlying
        // TabView. Wait for both sides of that transition before querying a tab item.
        let guruSheetContent = app.scrollViews["gativx-guru-screen-sheet"]
        let guruContentDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: guruSheetContent
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [guruContentDismissed], timeout: 10),
            .completed,
            "Guru's content must leave the hierarchy before the underlying tabs are queried."
        )
        XCTAssertTrue(
            app.tabBars.firstMatch.waitForExistence(timeout: 10),
            "The dashboard tab bar must be restored after Guru is dismissed."
        )

        // Reopen Guru and verify the edited goal survives sheet dismissal and
        // re-presentation, not merely the current in-memory text-field state.
        for _ in 0..<20 where !guruEntry.isHittable {
            scrollTowardBottom(scrollView)
        }
        XCTAssertTrue(guruEntry.isHittable, "Guru must remain reachable to verify the saved goal.")
        guruEntry.tap()
        let reopenedGuruScrollView = app.scrollViews["gativx-guru-screen-sheet"]
        XCTAssertTrue(reopenedGuruScrollView.waitForExistence(timeout: 5))
        let reopenedGoalField = app.textFields["gativx-guru-goal-sheet"]
        for _ in 0..<12 where !reopenedGoalField.isHittable {
            scrollTowardBottom(reopenedGuruScrollView)
        }
        XCTAssertTrue(reopenedGoalField.waitForExistence(timeout: 5))
        XCTAssertEqual(
            reopenedGoalField.value as? String,
            "Walk consistently",
            "Guru must restore the member's saved goal when the sheet is opened again."
        )
        app.buttons["gativx-guru-close"].tap()
        let reopenedGuruDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: reopenedGuruScrollView
        )
        XCTAssertEqual(XCTWaiter.wait(for: [reopenedGuruDismissed], timeout: 10), .completed)

        // Verify the dedicated Guru tab and curated resources before the
        // final Guru-to-Activity handoff. This keeps the Guru acceptance path
        // independent of unrelated tab navigation after Activity is opened.
        let missionsTab = tabButton(app, label: "Missions")
        XCTAssertTrue(missionsTab.waitForExistence(timeout: 10),
                      "The Missions tab must be available after the Guru sheet and Activity transition finish.")
        missionsTab.tap()
        // Assert the destination module rather than UITabButton.isSelected; on iOS 26 that property can stall a full accessibility snapshot.
        let missionsScreen = app.scrollViews["gativx-missions-screen"]
        XCTAssertTrue(missionsScreen.waitForExistence(timeout: 10),
                      "Selecting Missions must render its own screen.")
        XCTAssertTrue(app.staticTexts["TODAY · CONSISTENCY"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Begin walking mission"].exists)

        let guruTab = tabButton(app, label: "Guru")
        XCTAssertTrue(guruTab.waitForExistence(timeout: 5))
        guruTab.tap()
        // The dedicated Guru screen below is the navigation assertion.
        XCTAssertTrue(
            app.scrollViews["gativx-guru-screen-tab"].waitForExistence(timeout: 10),
            "The dedicated Guru tab must render its interactive coaching screen."
        )
        XCTAssertTrue(app.staticTexts["gativx-guru-heading"].waitForExistence(timeout: 5))
        let guidedLinksScrollView = app.scrollViews["gativx-guru-screen-tab"]
        let guidedLinks = [
            app.descendants(matching: .any)["gativx-guided-yoga"],
            app.descendants(matching: .any)["gativx-guided-strength"],
            app.descendants(matching: .any)["gativx-guided-cardio"],
            app.descendants(matching: .any)["gativx-guided-tai-chi"]
        ]
        // Guru is a long scroll view. Bring its lower guided-session links into
        // the accessibility tree before asserting that all six destinations exist.
        for _ in 0..<16 where guidedLinks.contains(where: { !$0.exists }) {
            scrollTowardBottom(guidedLinksScrollView)
        }
        for link in guidedLinks {
            XCTAssertTrue(link.waitForExistence(timeout: 5), "Missing a guided wellness destination.")
        }
        XCTAssertTrue(guidedLinks[0].label.contains("Beginner yoga"),
                      "The first curated movement destination must retain its beginner yoga label.")
        XCTAssertTrue(guidedLinks[3].label.contains("Dr Paul Lam"),
                      "Tai Chi must open a named instructor channel rather than a generic search page.")
        homeTab.tap()

        let activityTab = tabButton(app, label: "Activity")
        XCTAssertTrue(activityTab.waitForExistence(timeout: 10))
        activityTab.tap()
        // The destination screen is the meaningful navigation assertion here.
        // Querying UITabButton.isSelected during a SwiftUI sheet transition can
        // force a full accessibility snapshot and time out despite navigation.
        let activityScreen = app.scrollViews["gativx-activity-screen"]
        XCTAssertTrue(activityScreen.waitForExistence(timeout: 10),
                      "Selecting Activity must render its own screen rather than leave the Home dashboard visible.")
        XCTAssertTrue(app.staticTexts["ACTIVITY TRACKER"].waitForExistence(timeout: 5),
                      "The Activity screen must show the Activity Tracker controls.")
        let activityReportIdentifiers = [
            "gativx-session-report-steps",
            "gativx-session-report-motion-distance",
            "gativx-session-report-gps-distance",
            "gativx-session-report-moving-time",
            "gativx-session-report-calories"
        ]
        for identifier in activityReportIdentifiers {
            let metric = app.descendants(matching: .any)[identifier].firstMatch
            XCTAssertTrue(metric.waitForExistence(timeout: 5),
                          "Activity report is missing a source-aware metric: \(identifier)")
        }
        XCTAssertTrue(
            app.descendants(matching: .any)["gativx-session-report-steps"].firstMatch.label.contains("Not started"),
            "A session that has not started must say Not started, not display an unexplained dash."
        )
        let gpsDistanceLabel = app.descendants(matching: .any)["gativx-session-report-gps-distance"].firstMatch.label
        XCTAssertTrue(
            gpsDistanceLabel.contains("GPS fixes") || gpsDistanceLabel.contains("GPS route measurement only"),
            "GPS route distance must identify GPS as its source, including the idle/unavailable state."
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["gativx-session-report-motion-distance"].firstMatch.label.contains("Core Motion"),
            "Pedometer distance must be identified separately from GPS route distance."
        )

        // Verify the direct Guru action dismisses its sheet before opening Activity.
        homeTab.tap()
        for _ in 0..<20 where !guruEntry.isHittable {
            scrollTowardBottom(scrollView)
        }
        XCTAssertTrue(guruEntry.isHittable, "Guru must remain reachable after returning Home.")
        guruEntry.tap()
        let guruStartWalk = app.buttons["gativx-guru-start-walk"]
        let guruActionScrollView = app.scrollViews["gativx-guru-screen-sheet"]
        XCTAssertTrue(guruActionScrollView.waitForExistence(timeout: 5))
        for _ in 0..<20 where !guruStartWalk.isHittable {
            scrollTowardBottom(guruActionScrollView)
        }
        XCTAssertTrue(guruStartWalk.isHittable, "Guru must expose its direct Start a walk action.")
        guruStartWalk.tap()
        // The same accessibility identifier is intentionally reused by the
        // dedicated Guru tab beneath the sheet. Waiting for the button itself
        // to disappear is therefore invalid: it can reappear as the sheet closes.
        // Observe the sheet container and destination screen instead.
        let guruStartSheetContent = app.scrollViews["gativx-guru-screen-sheet"]
        let guruStartSheetDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: guruStartSheetContent
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [guruStartSheetDismissed], timeout: 10),
            .completed,
            "Starting a walk must finish dismissing the Guru sheet before tab navigation."
        )
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10),
                      "The dashboard tab bar must be restored after Guru starts a walk.")
        XCTAssertTrue(activityScreen.waitForExistence(timeout: 10),
                      "Guru's Start a walk action must open the Activity screen.")




    }

    func testProfileTabLoadsAndExposesMemberFields() {
        let app = XCUIApplication()
        launchFreshGuestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let profileTab = tabButton(app, label: "Profile")
        XCTAssertTrue(profileTab.waitForExistence(timeout: 5))
        profileTab.tap()
        XCTAssertTrue(app.descendants(matching: .any)["gativx-profile-screen"].waitForExistence(timeout: 10), "Selecting Profile must render the Profile Form. SwiftUI Form is exposed as a table on current iOS simulators, not consistently as a ScrollView.")
        // SwiftUI Form is not consistently exposed as an XCUI Table across
        // simulator runtimes. Anchor on real Profile content, then query fields
        // by stable identifiers without assuming their accessibility element type.
        XCTAssertTrue(app.descendants(matching: .any)["gativx-member-login-id"].waitForExistence(timeout: 5),
                      "Profile must show the current member identity or explicit local-only status.")
        XCTAssertTrue(app.staticTexts["Member account"].exists,
                      "The Profile Member account section must be visible after selecting its tab.")

        // Form rows may be surfaced as text fields, other elements, or a
        // platform-specific container. Search by identifier across all types and
        // swipe the active screen in short steps so virtualized rows are exposed.
        let profileFields: [(String, XCUIElement)] = [
            ("gativx-profile-height", app.descendants(matching: .any)["gativx-profile-height"].firstMatch),
            ("gativx-profile-weight", app.descendants(matching: .any)["gativx-profile-weight"].firstMatch),
            ("gativx-profile-target-weight", app.descendants(matching: .any)["gativx-profile-target-weight"].firstMatch),
            ("gativx-profile-name", app.descendants(matching: .any)["gativx-profile-name"].firstMatch),
            ("gativx-profile-date-of-birth", app.descendants(matching: .any)["gativx-profile-date-of-birth"].firstMatch)
        ]
        for (identifier, field) in profileFields {
            for _ in 0..<12 where !field.exists {
                app.swipeUp()
            }
            XCTAssertTrue(field.waitForExistence(timeout: 5),
                          "Profile field did not enter the accessibility hierarchy: \\(identifier). Current hierarchy: \\(app.debugDescription)")
        }

        let aboutFooter = app.staticTexts["Fitness guidance, not medical diagnosis or treatment."]
        // SwiftUI Form is not consistently exposed as a Table or ScrollView in
        // XCUI across simulator runtimes. Swipe within the identified Profile
        // container instead of asserting a particular accessibility container type.
        let profileContainer = app.descendants(matching: .any)["gativx-profile-screen"].firstMatch
        XCTAssertTrue(profileContainer.waitForExistence(timeout: 5),
                      "The identified Profile Form must remain available for scrolling.")
        for _ in 0..<16 where !aboutFooter.exists {
            let start = profileContainer.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.82))
            let end = profileContainer.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.24))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(aboutFooter.waitForExistence(timeout: 5),
                      "The Profile About section's safety guidance must remain reachable at the end of the form.")

    }

    func testProfileMeasurementsAndGenderPersistAcrossTabNavigation() {
        let app = XCUIApplication()
        launchFreshGuestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let missionsTab = tabButton(app, label: "Missions")
        XCTAssertTrue(missionsTab.waitForExistence(timeout: 5))
        missionsTab.tap()
        XCTAssertTrue(app.scrollViews["gativx-missions-screen"].waitForExistence(timeout: 10))

        let profileTab = tabButton(app, label: "Profile")
        XCTAssertTrue(profileTab.waitForExistence(timeout: 5))
        profileTab.tap()
        XCTAssertTrue(app.staticTexts["Member account"].waitForExistence(timeout: 5))

        let height = app.textFields["gativx-profile-height"]
        XCTAssertTrue(height.waitForExistence(timeout: 5))
        height.tap()
        height.typeText("176")
        let keyboardDone = app.buttons["gativx-profile-keyboard-done"]
        XCTAssertTrue(keyboardDone.waitForExistence(timeout: 5),
                      "The numeric Profile keyboard must provide a visible Done action.")
        keyboardDone.tap()
        XCTAssertFalse(app.keyboards.firstMatch.exists,
                       "Done must dismiss the numeric keyboard and restore navigation.")

        let weight = app.textFields["gativx-profile-weight"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        weight.tap()
        weight.typeText("84.5")
        XCTAssertTrue(keyboardDone.waitForExistence(timeout: 5))
        keyboardDone.tap()
        XCTAssertFalse(app.keyboards.firstMatch.exists)

        let gender = app.descendants(matching: .any)["gativx-profile-gender"].firstMatch
        for _ in 0..<12 where !gender.exists { app.swipeUp() }
        XCTAssertTrue(gender.waitForExistence(timeout: 5))
        gender.tap()
        let maleOption = app.buttons["Male"]
        XCTAssertTrue(maleOption.waitForExistence(timeout: 5),
                      "The gender picker must expose the selected option.")
        maleOption.tap()

        let back = app.buttons["gativx-profile-back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.scrollViews["gativx-missions-screen"].waitForExistence(timeout: 10),
                      "Profile Back must return to the module that was open before Profile.")

        let profileAgain = tabButton(app, label: "Profile")
        XCTAssertTrue(profileAgain.waitForExistence(timeout: 5))
        profileAgain.tap()

        // SwiftUI Form preserves its previous scroll offset when the Profile tab
        // is reopened. Return to the top before asserting the account section,
        // then scroll back to the measurement controls if they are off-screen.
        let memberAccountHeading = app.staticTexts["Member account"]
        for _ in 0..<12 where !memberAccountHeading.isHittable {
            app.swipeDown()
        }
        XCTAssertTrue(memberAccountHeading.waitForExistence(timeout: 5),
                      "Reopened Profile must expose its account section after returning to the top.")

        let restoredHeight = app.textFields["gativx-profile-height"]
        let restoredWeight = app.textFields["gativx-profile-weight"]
        for _ in 0..<12 where !restoredHeight.exists || !restoredWeight.exists {
            app.swipeUp()
        }
        XCTAssertTrue(restoredHeight.waitForExistence(timeout: 5))
        XCTAssertTrue(restoredWeight.waitForExistence(timeout: 5))
        XCTAssertTrue((restoredHeight.value as? String ?? "").contains("176"),
                      "Height must remain saved after leaving and reopening Profile.")
        XCTAssertTrue((restoredWeight.value as? String ?? "").contains("84.5"),
                      "Current weight must remain saved after leaving and reopening Profile.")
        // Gender sits below the measurement fields in the Profile Form.
        // Reopen the lazy Form section in the viewport before querying its picker.
        let restoredGender = app.descendants(matching: .any)["gativx-profile-gender"].firstMatch
        for _ in 0..<12 where !restoredGender.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(restoredGender.waitForExistence(timeout: 5),
                      "Reopened Profile must expose its selected Gender control.")
        let restoredGenderValue = (restoredGender.value as? String ?? "") + " " + restoredGender.label
        XCTAssertTrue(restoredGenderValue.localizedCaseInsensitiveContains("male"),
                      "Gender must remain saved after leaving and reopening Profile.")
    }

    func testHomeStartWalkNavigatesWithoutStartingSession() {
        let app = XCUIApplication()
        launchFreshGuestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let homeStart = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] %@", "START WALK")
        ).firstMatch
        XCTAssertTrue(homeStart.waitForExistence(timeout: 5))
        homeStart.tap()

        let activityTab = tabButton(app, label: "Activity")
        XCTAssertTrue(activityTab.waitForExistence(timeout: 5))
        XCTAssertTrue(app.scrollViews["gativx-activity-screen"].waitForExistence(timeout: 10),
                       "Home START WALK must navigate to Activity.")
        XCTAssertTrue(app.scrollViews["gativx-activity-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Start Walk"].waitForExistence(timeout: 5),
                      "The Activity screen must present the explicit start action.")
        XCTAssertFalse(app.buttons["Finish & save activity"].exists,
                       "Navigating from Home must not silently start GPS or pedometer recording.")
    }


    private func waitForKeyboard(_ app: XCUIApplication, timeout: TimeInterval = 5) -> Bool {
        app.keyboards.firstMatch.waitForExistence(timeout: timeout)
    }

    private func waitForKeyboardFocus(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let focused = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "hasKeyboardFocus == true"),
            object: element
        )
        return XCTWaiter.wait(for: [focused], timeout: timeout) == .completed
    }

    func testFailedSignInReturnsWelcomeScreenToTop() {
        let app = XCUIApplication()
        app.launchArguments.append("GATIVX_UI_TEST_INVALID_CREDENTIALS")
        launchFreshGuestApp(app)

        let welcomeHeading = app.staticTexts["gativx-welcome-heading"]
        XCTAssertTrue(welcomeHeading.waitForExistence(timeout: 10))
        XCTAssertTrue(welcomeHeading.isHittable, "The welcome heading must be visible on first launch.")

        // The production welcome screen now defaults to existing-member sign-in.
        // Do not toggle into account creation: this test must exercise the failed
        // sign-in recovery path and must never submit a real signup request.
        XCTAssertTrue(app.staticTexts["WELCOME BACK TO GATIVX"].exists,
                      "The first-run form must be the existing-member sign-in form.")
        XCTAssertFalse(app.textFields["gativx-mobile-field"].exists,
                       "A failed-sign-in test must not enter the new-account form.")
        let welcomeScroll = app.scrollViews.firstMatch
        XCTAssertTrue(welcomeScroll.waitForExistence(timeout: 5))

        let email = app.textFields["gativx-email-field"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        // Use the field's centre rather than relying on a scroll-adjusted
        // accessibility tap; wait for the keyboard before typing so XCTest does
        // not race the welcome Form's first-responder transition.
        XCTAssertTrue(email.isHittable, "The sign-in email field must be reachable before tapping.")
        email.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitForKeyboardFocus(email), "The email field must become the active input before typing.")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5),
                      "Tapping the email field must present the keyboard before typing.")
        email.typeText("not-a-real-member@example.com")

        let password = app.secureTextFields["gativx-password-field"]
        XCTAssertTrue(password.waitForExistence(timeout: 5))
        // Tapping a control below the email field asks XCTest to scroll it into
        // the keyboard-adjusted viewport. A ScrollView swipe while the keyboard
        // owns the lower screen does not reliably perform that reveal on iOS 26.
        password.tap()
        XCTAssertTrue(waitForKeyboardFocus(password), "The password field must become the active input before typing.")
        XCTAssertTrue(password.isHittable, "The password field must be reachable after XCTest scrolls it above the open keyboard.")
        password.typeText("WrongPassword123!")

        let submit = app.buttons["gativx-auth-submit"]
        for _ in 0..<6 where !submit.isHittable {
            welcomeScroll.swipeUp()
        }
        XCTAssertTrue(submit.isHittable, "Sign-in must remain reachable after entering credentials.")
        submit.tap()

        let invalidCredentials = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "Email or password is incorrect")
        ).firstMatch
        XCTAssertTrue(invalidCredentials.waitForExistence(timeout: 5))

        let headingVisible = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: welcomeHeading
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [headingVisible], timeout: 5),
            .completed,
            "After a failed sign-in, GATIVX must return the welcome heading to the visible top of the screen."
        )
    }

}