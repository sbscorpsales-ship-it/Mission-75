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

    private func launchFreshUITestApp(_ app: XCUIApplication) {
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

    func testDashboardDailyMovementSummaryShowsLiveMetricFields() {
        let app = XCUIApplication()
        launchFreshUITestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let summaryButton = app.buttons["gativx-header-daily-summary"]
        XCTAssertTrue(summaryButton.waitForExistence(timeout: 5),
                      "The dashboard header must expose the Daily summary action.")
        summaryButton.tap()

        let summaryHeading = app.staticTexts["gativx-daily-summary"]
        XCTAssertTrue(summaryHeading.waitForExistence(timeout: 5),
                      "Daily summary must open the live movement summary sheet.")
        XCTAssertTrue(app.staticTexts["Steps"].exists,
                      "Daily summary must expose the step metric.")
        XCTAssertTrue(app.staticTexts["km"].exists,
                      "Daily summary must expose the distance metric.")
        XCTAssertTrue(app.staticTexts["Est. kcal"].exists,
                      "Daily summary must expose the estimated active-calorie metric.")

        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertFalse(summaryHeading.exists,
                       "Done must dismiss the Daily summary sheet.")
    }

    func testLaunchSplashShowsTheExactApprovedLogoArtwork() {
        let app = XCUIApplication()
        app.launchArguments.append("-ui-testing")
        app.launchEnvironment["GATIVX_UI_TEST_SHOW_SPLASH"] = "1"
        app.launch()

        let logo = app.images["gativx-splash-approved-logo"]
        XCTAssertTrue(logo.waitForExistence(timeout: 5),
                      "The launch splash must show the exact approved GATIVX logo artwork.")
        XCTAssertEqual(logo.label, "Approved GATIVX logo")
        XCTAssertTrue(app.staticTexts["gativx-splash-loading-status"].waitForExistence(timeout: 5),
                      "The launch splash must expose its loading status to accessibility.")
        let splashAcronym = app.staticTexts["gativx-splash-acronym"]
        XCTAssertTrue(splashAcronym.exists,
                      "The launch splash must retain the approved GATIVX acronym.")
        XCTAssertEqual(splashAcronym.label, "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE",
                       "The launch splash must use the unified GATIVX acronym.")
        XCTAssertTrue(app.staticTexts["gativx-splash-attribution"].exists,
                      "The launch splash must retain the Param IT Solutions attribution.")
    }

    func testFirstLaunchOnboardingLeadsToExistingLoginFlow() {
        let app = XCUIApplication()
        app.launchEnvironment["GATIVX_UI_TEST_RESET_ONBOARDING"] = "1"
        app.launch()
        let heading = app.staticTexts["gativx-onboarding-heading"]
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
        XCTAssertTrue(app.images["gativx-onboarding-logo"].exists)
        let onboardingAcronym = app.staticTexts["gativx-onboarding-acronym"]
        XCTAssertTrue(onboardingAcronym.exists)
        XCTAssertEqual(onboardingAcronym.label, "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE",
                       "Onboarding must use the unified GATIVX acronym.")
        XCTAssertTrue(app.staticTexts["gativx-onboarding-brand"].exists)
        app.buttons["gativx-onboarding-get-started"].tap()
        XCTAssertTrue(app.staticTexts["WELCOME BACK TO GATIVX"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["gativx-email-field"].exists)
        XCTAssertTrue(app.secureTextFields["gativx-password-field"].exists)
    }

    func testWelcomeRequiresRegisteredAccountAndDoesNotOfferGuestEntry() {
        let app = XCUIApplication()
        launchFreshUITestApp(app)

        XCTAssertTrue(app.textFields["gativx-email-field"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.secureTextFields["gativx-password-field"].exists)
        XCTAssertTrue(app.buttons["gativx-auth-submit"].exists)
        XCTAssertTrue(app.buttons["gativx-auth-mode-toggle"].exists,
                      "Registered members must be able to switch between sign-in and account creation.")
        XCTAssertTrue(app.buttons["gativx-forgot-password"].exists,
                      "The registered-account sign-in flow must expose password recovery.")
        XCTAssertTrue(app.staticTexts["gativx-account-required-note"].exists)
        XCTAssertFalse(app.buttons["gativx-guest-tester-entry"].exists,
                       "The released app must not offer guest or tester account access.")

        app.buttons["gativx-auth-mode-toggle"].tap()
        XCTAssertTrue(app.staticTexts["CREATE YOUR GATIVX ACCOUNT"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["gativx-mobile-field"].waitForExistence(timeout: 5),
                      "Account creation must request a mobile number as well as email and password.")
        XCTAssertTrue(app.textFields["gativx-email-field"].exists)
        XCTAssertTrue(app.secureTextFields["gativx-password-field"].exists)
        app.buttons["gativx-auth-mode-toggle"].tap()
        XCTAssertTrue(app.staticTexts["WELCOME BACK TO GATIVX"].waitForExistence(timeout: 5))
    }

    func testDashboardAndActivityExposeMovementMetricsAndSourceLabels() {
        let app = XCUIApplication()
        launchFreshUITestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10),
                      "Local-only dashboard entry must remain available to debug UI tests.")
        guestEntry.tap()

        let dashboard = app.scrollViews["gativx-home-dashboard"]
        XCTAssertTrue(dashboard.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-dashboard-header"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["gativx-header-daily-summary"].exists)
        XCTAssertTrue(app.buttons["gativx-header-profile"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["gativx-daily-step-counter"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-ring-steps"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-ring-active-calories"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-ring-heart-points"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-todays-mission"].firstMatch.waitForExistence(timeout: 5))

        let expectedHomeMetrics = [
            "gativx-metric-distance",
            "gativx-metric-active-time",
            "gativx-metric-calories",
            "gativx-metric-floors-ascended"
        ]
        for identifier in expectedHomeMetrics {
            let metric = app.descendants(matching: .any)[identifier].firstMatch
            for _ in 0..<20 where !metric.exists {
                scrollTowardBottom(dashboard)
            }
            XCTAssertTrue(metric.waitForExistence(timeout: 2), "Home is missing movement metric: \(identifier)")
        }

        let activityTab = tabButton(app, label: "Activity")
        XCTAssertTrue(activityTab.waitForExistence(timeout: 5))
        activityTab.tap()
        XCTAssertTrue(app.scrollViews["gativx-activity-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["ACTIVITY TRACKER"].waitForExistence(timeout: 5))

        let activityMetrics = [
            "gativx-session-report-steps",
            "gativx-session-report-motion-distance",
            "gativx-session-report-gps-distance",
            "gativx-session-report-moving-time",
            "gativx-session-report-calories"
        ]
        for identifier in activityMetrics {
            XCTAssertTrue(app.descendants(matching: .any)[identifier].firstMatch.waitForExistence(timeout: 5),
                          "Activity report is missing source-aware metric: \(identifier)")
        }
        XCTAssertTrue(app.descendants(matching: .any)["gativx-session-report-steps"].firstMatch.label.contains("Not started"))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-session-report-motion-distance"].firstMatch.label.contains("Core Motion"))
        let gpsLabel = app.descendants(matching: .any)["gativx-session-report-gps-distance"].firstMatch.label
        XCTAssertTrue(gpsLabel.contains("GPS fixes") || gpsLabel.contains("GPS route measurement only"))
    }

    func testSlideOutModuleMenuNavigatesToActivity() {
        let app = XCUIApplication()
        launchFreshUITestApp(app)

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

    func testPrimaryNavigationKeepsGuruContextualAndShowsCommunityDestination() {
        let app = XCUIApplication()
        launchFreshUITestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        for destination in ["Home", "Activity", "Mission", "Community", "Profile"] {
            XCTAssertTrue(tabButton(app, label: destination).exists,
                          "The approved primary navigation must include \(destination).")
        }
        XCTAssertFalse(tabBar.buttons["gativx-tab-guru"].exists,
                       "Guru must remain a contextual destination, not a sixth or substituted primary tab.")

        tabButton(app, label: "Community").tap()
        XCTAssertTrue(app.descendants(matching: .any)["gativx-community-screen"].waitForExistence(timeout: 5))
        let unavailableNotice = app.descendants(matching: .any)["gativx-community-unavailable"]
        XCTAssertTrue(unavailableNotice.waitForExistence(timeout: 5),
                      "The app must state that Community services are unavailable instead of implying that an empty feed is real content.")
        XCTAssertTrue(unavailableNotice.label.contains("Community is not connected in this build yet."),
                      "The visible Community notice must explain that the service is not connected.")
    }

    func testGuruModeFullScreenGoalJourneyAndActions() {
        let app = XCUIApplication()
        launchFreshUITestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let homeScrollView = app.scrollViews["gativx-home-dashboard"]
        XCTAssertTrue(homeScrollView.waitForExistence(timeout: 10))
        let guruEntry = app.buttons["gativx-guru-entry"]
        for _ in 0..<20 where !guruEntry.isHittable {
            scrollTowardBottom(homeScrollView)
        }
        XCTAssertTrue(guruEntry.isHittable, "The Home Guru card must be reachable.")
        guruEntry.tap()

        let guruScreen = app.scrollViews["gativx-guru-screen"]
        XCTAssertTrue(guruScreen.waitForExistence(timeout: 10),
                      "The Home Guru card must open the single full-screen Guru experience.")
        XCTAssertTrue(app.buttons["gativx-guru-dismiss"].waitForExistence(timeout: 5),
                      "Contextual Guru must provide a clear way back to the five-destination app shell.")
        XCTAssertTrue(app.staticTexts["gativx-guru-heading"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["gativx-guru-avatar"].waitForExistence(timeout: 5),
                       "Guru Gati must be the visible hero of the coaching experience.")
        XCTAssertTrue(app.staticTexts["YOUR GOAL JOURNEY"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["gativx-guru-ikigai-heading"].exists)
        XCTAssertTrue(app.textFields["gativx-guru-ikigai-answer"].exists)
        XCTAssertTrue(app.staticTexts["ONE PRACTICAL NEXT ACTION"].exists)
        XCTAssertTrue(app.staticTexts["TODAY'S PERSONAL PLAN"].exists)

        let goalField = app.textFields["gativx-guru-goal-field"]
        for _ in 0..<12 where !goalField.isHittable {
            scrollTowardBottom(guruScreen)
        }
        XCTAssertTrue(goalField.isHittable, "The Guru goal field must be visible before editing.")
        let keyboard = app.keyboards.firstMatch
        let logGoalFieldState: (String) -> Void = { checkpoint in
            let value = goalField.value.map { String(describing: $0) } ?? "<nil>"
            let focus = (goalField.value(forKey: "hasKeyboardFocus") as? Bool) ?? false
            let keyboardExists = keyboard.exists
            let details = """
            GATIVX Guru goal diagnostic [\(checkpoint)]
            identifier=\(goalField.identifier)
            label=\(goalField.label)
            placeholder=\(goalField.placeholderValue ?? "<nil>")
            value=\(value)
            isHittable=\(goalField.isHittable)
            hasFocus/isFocused=\(focus)
            keyboardExists=\(keyboardExists)
            """
            print(details)
            XCTContext.runActivity(named: "Guru goal field diagnostic: \(checkpoint)") { activity in
                let attachment = XCTAttachment(string: details + "\n\nAccessibility hierarchy:\n" + app.debugDescription)
                attachment.name = "Guru goal \(checkpoint)"
                attachment.lifetime = .keepAlways
                activity.add(attachment)
            }
        }

        goalField.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        logGoalFieldState("immediately after tap 1")
        let keyboardAfterFirstTap = keyboard.waitForExistence(timeout: 10)
        print("GATIVX Guru keyboard after tap 1: \(keyboardAfterFirstTap)")
        logGoalFieldState("after keyboard wait following tap 1")
        guard keyboardAfterFirstTap else {
            XCTFail("Tapping the Guru goal field must open text input.\n\(app.debugDescription)")
            return
        }
        // Re-tap the visible field to check whether focus and keyboard remain
        // attached to the intended TextField before XCTest enters text.
        goalField.tap()
        logGoalFieldState("immediately after tap 2")
        logGoalFieldState("immediately before typeText")
        goalField.typeText("Walk consistently")
        let enteredGoal = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", "Walk consistently"),
            object: goalField
        )
        let enteredGoalResult = XCTWaiter.wait(for: [enteredGoal], timeout: 15)
        if enteredGoalResult != .completed {
            XCTContext.runActivity(named: "Guru goal typing failure accessibility hierarchy") { activity in
                let attachment = XCTAttachment(string: app.debugDescription)
                attachment.name = "Guru goal typing failure hierarchy"
                attachment.lifetime = .keepAlways
                activity.add(attachment)
            }
            logGoalFieldState("failure after typing Walk consistently")
        }
        XCTAssertEqual(
            enteredGoalResult,
            .completed,
            "The full-screen Guru goal editor must accept and retain typed text."
        )

        let keyboardDone = app.buttons["gativx-guru-keyboard-done"]
        XCTAssertTrue(keyboardDone.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboardDone.isHittable,
                      "Guru must expose an accessible Done action while the keyboard is open.")
        keyboardDone.tap()
        let keyboardDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: keyboard
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [keyboardDismissed], timeout: 10),
            .completed,
            "The Guru Done action must dismiss the keyboard before journey navigation."
        )
        XCTAssertEqual(goalField.value as? String, "Walk consistently",
                       "Saving the Guru goal must commit the entered value.")

        goalField.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        goalField.typeText(" unsaved")
        let unsavedDraft = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", "unsaved"),
            object: goalField
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [unsavedDraft], timeout: 10),
            .completed,
            "The cancel regression must first create a distinct unsaved draft."
        )
        let keyboardCancel = app.buttons["gativx-guru-keyboard-cancel"]
        XCTAssertTrue(keyboardCancel.waitForExistence(timeout: 5))
        keyboardCancel.tap()
        XCTAssertEqual(goalField.value as? String, "Walk consistently",
                       "Cancel must discard a draft without overwriting the saved goal.")

        XCTAssertTrue(app.textFields["gativx-guru-purpose"].exists)
        XCTAssertTrue(app.textFields["gativx-guru-emotion"].exists)
        XCTAssertTrue(app.textFields["gativx-guru-current-concern"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["gativx-guru-diet-preference"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["gativx-guru-fitness-level"].exists)

        let durationPicker = app.segmentedControls["gativx-journey-duration"]
        XCTAssertTrue(durationPicker.waitForExistence(timeout: 5))
        durationPicker.buttons["180 days"].tap()
        let startJourney = app.buttons["gativx-start-journey"]
        for _ in 0..<30 where !(startJourney.exists && startJourney.isHittable) {
            scrollTowardBottom(guruScreen)
        }
        XCTAssertTrue(startJourney.waitForExistence(timeout: 5) && startJourney.isHittable,
                      "A saved goal must enable the Start journey action in the Guru screen.")
        startJourney.tap()
        XCTAssertTrue(app.staticTexts["DAY 1 OF 180"].waitForExistence(timeout: 5))
        durationPicker.buttons["30 days"].tap()
        XCTAssertTrue(app.staticTexts["DAY 1 OF 180"].exists,
                      "Changing the next duration must not rewrite the active 180-day journey.")
        XCTAssertFalse(app.staticTexts["DAY 1 OF 30"].exists)

        let useSuggestion = app.buttons["Use Guru's suggestion"]
        XCTAssertTrue(useSuggestion.waitForExistence(timeout: 5))
        useSuggestion.tap()
        let nextAction = app.textFields["gativx-guru-next-action"]
        XCTAssertTrue(nextAction.waitForExistence(timeout: 5))
        XCTAssertFalse((nextAction.value as? String ?? "").isEmpty,
                       "Accepting Guru's suggestion must populate the member's next action.")

        let guruDismiss = app.buttons["gativx-guru-dismiss"]
        XCTAssertTrue(guruDismiss.waitForExistence(timeout: 5))
        guruDismiss.tap()
        XCTAssertTrue(homeScrollView.waitForExistence(timeout: 10))
        let missionTitle = app.staticTexts["gativx-member-mission-title"]
        XCTAssertTrue(missionTitle.waitForExistence(timeout: 5))
        XCTAssertEqual(missionTitle.label, "Walk consistently",
                       "The Home mission banner must use the member's own Guru goal.")

        let homeGuruEntry = app.buttons["gativx-guru-entry"]
        for _ in 0..<20 where !homeGuruEntry.isHittable {
            scrollTowardBottom(homeScrollView)
        }
        XCTAssertTrue(homeGuruEntry.isHittable,
                      "Guru must remain reachable contextually from Home rather than as a sixth navigation destination.")
        homeGuruEntry.tap()
        XCTAssertTrue(guruScreen.waitForExistence(timeout: 10),
                      "Reopening contextual Guru must restore the same coaching experience.")
        for _ in 0..<12 where !goalField.isHittable {
            scrollTowardTop(guruScreen)
        }
        XCTAssertEqual(goalField.value as? String, "Walk consistently",
                       "The saved Guru goal must remain available after dismissal and reopening.")

        let guidedLinks = [
            app.descendants(matching: .any)["gativx-guided-yoga"],
            app.descendants(matching: .any)["gativx-guided-strength"],
            app.descendants(matching: .any)["gativx-guided-cardio"],
            app.descendants(matching: .any)["gativx-guided-tai-chi"]
        ]
        for _ in 0..<20 where guidedLinks.contains(where: { !$0.exists }) {
            scrollTowardBottom(guruScreen)
        }
        for link in guidedLinks {
            XCTAssertTrue(link.waitForExistence(timeout: 5),
                          "Guru must expose each curated guided movement destination.")
        }
        XCTAssertTrue(guidedLinks[0].label.contains("Beginner yoga"))
        XCTAssertTrue(guidedLinks[3].label.contains("Dr Paul Lam"))
        let brandSignature = app.descendants(matching: .any)["gativx-brand-signature"].firstMatch
        XCTAssertTrue(brandSignature.waitForExistence(timeout: 5),
                      "The full-screen Guru page must retain the Param IT Solutions, Belgaum brand signature.")

        let guruStartWalk = app.buttons["gativx-guru-start-walk"]
        XCTAssertTrue(guruStartWalk.waitForExistence(timeout: 5),
                      "Guru must expose its direct Start a walk action.")
        // XCTest's tap scrolls an existing off-screen button into view. Do not
        // require it to be hittable before the framework performs that scroll.
        guruStartWalk.tap()
        let activityScreen = app.scrollViews["gativx-activity-screen"]
        XCTAssertTrue(activityScreen.waitForExistence(timeout: 10),
                      "Guru's Start a walk action must navigate to Activity.")
        XCTAssertTrue(app.buttons["Start Walk"].waitForExistence(timeout: 5),
                      "Guru navigation must not silently start an activity session.")
        XCTAssertFalse(app.buttons["Finish & save activity"].exists)
    }

    func testProfileTabLoadsAndExposesMemberFields() {
        let app = XCUIApplication()
        launchFreshUITestApp(app)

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
        launchFreshUITestApp(app)

        let guestEntry = app.buttons["gativx-continue-guest"]
        XCTAssertTrue(guestEntry.waitForExistence(timeout: 10))
        guestEntry.tap()

        let missionsTab = tabButton(app, label: "Mission")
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
        for _ in 0..<12 where !gender.isHittable { app.swipeUp() }
        XCTAssertTrue(gender.waitForExistence(timeout: 5))
        gender.tap()
        // SwiftUI .menu Picker options can be exposed as menu items rather than buttons.
        // Match the accessible label across element types so the test verifies the
        // actual option without depending on one XCTest element classification.
        let maleOption = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Male"))
            .firstMatch
        XCTAssertTrue(maleOption.waitForExistence(timeout: 10),
                      "The gender picker must expose the Male option as an accessible menu choice.")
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
        launchFreshUITestApp(app)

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
        launchFreshUITestApp(app)

        let welcomeHeading = app.staticTexts["gativx-welcome-heading"]
        XCTAssertTrue(welcomeHeading.waitForExistence(timeout: 10))
        XCTAssertTrue(welcomeHeading.isHittable, "The welcome heading must be visible on first launch.")

        let welcomeAcronym = app.staticTexts["gativx-welcome-acronym"]
        let welcomeBrand = app.staticTexts["gativx-welcome-brand"]
        XCTAssertTrue(welcomeAcronym.waitForExistence(timeout: 5),
                      "The Welcome screen must show the GATIVX acronym.")
        XCTAssertTrue(welcomeBrand.waitForExistence(timeout: 5),
                      "The Welcome screen must show the Param IT Solutions attribution.")
        XCTAssertEqual(welcomeAcronym.label, "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE",
                       "The complete GATIVX acronym must remain on one line.")
        XCTAssertLessThanOrEqual(welcomeAcronym.frame.height, 16,
                                 "The GATIVX acronym must render as a single compact line.")
        XCTAssertEqual(welcomeBrand.label, "Param IT Solutions™, Belgaum")
        XCTAssertGreaterThanOrEqual(welcomeBrand.frame.minY, welcomeAcronym.frame.maxY,
                                    "The brand attribution must sit directly beneath the acronym.")
        XCTAssertLessThanOrEqual(welcomeBrand.frame.minY - welcomeAcronym.frame.maxY, 8,
                                 "The brand attribution must remain directly beneath the acronym.")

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
        let focusedEmail = app.textFields["gativx-email-field-focused"]
        XCTAssertTrue(focusedEmail.waitForExistence(timeout: 5),
                      "The email field must become the active input before typing.")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5),
                      "Tapping the email field must present the keyboard before typing.")
        focusedEmail.typeText("not-a-real-member@example.com")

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

