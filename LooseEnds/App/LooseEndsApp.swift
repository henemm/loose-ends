import OSLog
import SwiftData
import SwiftUI

@main
struct LooseEndsApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var macDelegate
    #elseif os(iOS)
    /// Device token and silent wake-up (#795 S5c-2a).
    @UIApplicationDelegateAdaptor(IOSAppDelegate.self) private var iosDelegate
    #endif
    let container: ModelContainer
    let enrichment: EnrichmentCoordinator
    let notifications: DueNotificationCenter
    /// The "Next up" widget follows every save and import, window or not (#883).
    let widgetReload: WidgetReload
    let calendar: CalendarBridge
    /// Which fields a task offers (#538); one choice on every device.
    let fieldSettings: FieldSettingsStore
    /// The account for Claude (#615 S4c-1); nil in every build whose switch `LEAccountEnabled` is off.
    let account: AccountState?
    /// The occasions for the pass for Claude (#795 S3b-1); nil without an account.
    let claudeSync: ClaudeSyncTrigger?

    init() {
        LaunchTimings.mark(.initStart)
        // Startargument der Kaltstart-Messung (#22): öffnet die Erfassung wie das Control.
        if LaunchTimings.kind(arguments: ProcessInfo.processInfo.arguments) == .automated {
            CaptureRequest.shared.pending = true
        }
        #if DEBUG
        Self.initializeCloudKitSchemaIfAsked()
        #endif
        LaunchTimings.mark(.containerStart)
        do {
            container = try ModelContainerFactory.make()
        } catch {
            fatalError("Could not open the Loose Ends store: \(error)")
        }
        LaunchTimings.mark(.containerEnd)
        Self.seedLeftoversIfAsked(in: container)
        Self.seedOldSeriesIfAsked(in: container)
        Self.seedClaudeChangeIfAsked(in: container)
        Self.seedNowOrderIfAsked(in: container)
        Self.seedLooseOrderIfAsked(in: container)
        // Rules only, no on-device model in the product path (ADR-22, #982).
        enrichment = EnrichmentCoordinator(container: container, savedPlaces: { SavedPlacesStore.shared.places })
        #if os(iOS)
        Self.seedPlaceTaskIfAsked(in: container)
        let places: (any PlaceReconciling)? = PlaceNotificationCenter(container: container)
        #else
        let places: (any PlaceReconciling)? = nil
        #endif
        notifications = DueNotificationCenter(container: container, places: places)
        notifications.activate()
        widgetReload = WidgetReload()
        widgetReload.start()
        #if os(iOS)
        // The plan holds without an app start (#553): registered before launch ends, as the system requires.
        BackgroundRefresh.register(notifications)
        #endif
        // #882: every UI-test launch starts with "Loose Ends" as the default; a failed test never hands its pick on.
        if ModelContainerFactory.isUITesting { CalendarSync.setDeviceDefault(nil) }
        calendar = CalendarBridge(container: container)
        fieldSettings = FieldSettingsStore.forApp()
        fieldSettings.activate()
        // Reads only the store, sends nothing (ADR-21).
        account = AccountWiring.forApp(info: Bundle.main.infoDictionary, arguments: ProcessInfo.processInfo.arguments)
        // Only with an account; silent under tests (#795 S3b-1).
        claudeSync = ClaudeSyncTrigger.forApp(account: account, container: container)
        claudeSync?.start()
        // The silent wake-up (#795 S5c-2a): only with an account, silent under tests like the trigger.
        let push = PushWakeUp.forApp(account: account, trigger: claudeSync,
                                     silent: ModelContainerFactory.isRunningTests || ModelContainerFactory.isUITesting)
        PushWakeUp.current = push
        push?.observeSignIn()
        if ModelContainerFactory.isUITesting { MainThreadWatchdog.start() }
        LaunchTimings.mark(.initEnd)
    }

    #if DEBUG
    /// With `-LEInitializeCloudKitSchema` the process only writes the CloudKit schema and exits
    /// (0 success, 1 failure, #175) — before the factory, so the app-group store is never opened.
    private static func initializeCloudKitSchemaIfAsked() {
        let isTestRun = ModelContainerFactory.isRunningTests || ModelContainerFactory.isUITesting
        guard CloudKitSchemaInitializer.shouldRun(
            arguments: ProcessInfo.processInfo.arguments, isDebugBuild: true, isTestRun: isTestRun
        ) else { return }
        do {
            try CloudKitSchemaInitializer.run()
            exit(0)
        } catch {
            Logger(subsystem: "com.henning.looseends", category: "Persistence")
                .error("Schema-Initialisierung fehlgeschlagen: \(error, privacy: .public)")
            exit(1)
        }
    }
    #endif

    #if os(iOS)
    /// The task the pushed place notification names in `PlaceNotificationTapTests` (#240), only under
    /// `--ui-testing-places` and only in the in-memory store. Lined up, so it stands on the start screen.
    private static func seedPlaceTaskIfAsked(in container: ModelContainer) {
        guard ModelContainerFactory.isUITesting,
              ProcessInfo.processInfo.arguments.contains(PlaceNotifications.testArgument),
              let id = UUID(uuidString: "00000000-0000-0000-0000-000000000240") else { return }
        let task = TaskItem(rawText: "UI test place")
        task.id = id
        task.title = "UI test place"
        task.status = .active
        task.nextRank = 1
        task.place = TaskPlace(name: "Post office", latitude: 51.99563, longitude: 7.71357, event: .arrive)
        container.mainContext.insert(task)
        do {
            try container.mainContext.save()
        } catch {
            Logger(subsystem: "com.henning.looseends", category: "Notifications")
                .error("Seeding the place test task failed: \(error, privacy: .public)")
        }
    }
    #endif

    /// Henning's case of 2026-10-23 for `StartNumberTests` (#637), only under `--ui-testing-leftovers` and
    /// only in the in-memory store: four deadlines passed (one lined up) and one more task lined up, so the
    /// app icon and "Now" both say 5.
    private static func seedLeftoversIfAsked(in container: ModelContainer) {
        guard ModelContainerFactory.isUITesting,
              ProcessInfo.processInfo.arguments.contains("--ui-testing-leftovers") else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let seeds: [(title: String, daysAgo: Int?, rank: Double?)] = [
            ("Altpapier und Altglas zur Mülldeponie bringen", 2, 1),
            ("Friederich zum Thema Apfel Champagner schreiben", nil, 2),
            ("Steuerunterlagen sortieren", 3, nil),
            ("Geburtstagskarte für Oma schreiben", 1, nil),
            ("Fahrradkette ölen", 4, nil),
        ]
        for seed in seeds {
            let task = TaskItem(rawText: seed.title)
            task.title = seed.title
            task.status = .active
            task.nextRank = seed.rank
            task.dueDate = seed.daysAgo.flatMap { calendar.date(byAdding: .day, value: -$0, to: today) }
            container.mainContext.insert(task)
        }
        do {
            try container.mainContext.save()
        } catch {
            Logger(subsystem: "com.henning.looseends", category: "App")
                .error("Seeding the leftover test tasks failed: \(error, privacy: .public)")
        }
    }

    /// The default order of "Now" for `StartNumberTests` (#1044), only under `--ui-testing-now-order` and only
    /// in the in-memory store: two appointments today at 09:30 and 14:00, "Anna anrufen" lined up with the slot
    /// 10:00, a deadline today without a time and one more lined up. Times on the day of `ViewRules.clock()`,
    /// which stands at 08:00 under this argument, so both appointments lie ahead at any hour.
    /// `--ui-testing-now-passed` adds (#1060) "Bäcker" at 00:01, passed for this clock and for the real one the
    /// margin reads, and "Blumen gießen" lined up with slot 0 above it.
    private static func seedNowOrderIfAsked(in container: ModelContainer) {
        guard ModelContainerFactory.isUITesting,
              ProcessInfo.processInfo.arguments.contains("--ui-testing-now-order") else { return }
        let calendar = Calendar.current
        let clock = ViewRules.clock()
        let today = calendar.startOfDay(for: clock)
        func at(_ minutes: Int) -> Date { calendar.date(byAdding: .minute, value: minutes, to: today) ?? today }
        var seeds: [(title: String, due: Date?, hasTime: Bool, rank: Double?, slot: Double?)] = [
            ("Telefonat", at(14 * 60), true, nil, nil),
            ("Wäsche", nil, false, 2, nil),
            ("Steuerbescheid", today, false, nil, nil),
            ("Anna anrufen", nil, false, 1, 600),
            ("Zahnarzt", at(9 * 60 + 30), true, nil, nil),
        ]
        if ProcessInfo.processInfo.arguments.contains("--ui-testing-now-passed") {
            seeds += [("Bäcker", at(1), true, nil, nil), ("Blumen gießen", nil, false, 3, 0)]
        }
        for seed in seeds {
            let task = TaskItem(rawText: seed.title)
            task.title = seed.title
            task.status = .active
            task.dueDate = seed.due
            task.dueHasTime = seed.hasTime
            task.nextRank = seed.rank
            task.nowSlot = seed.slot
            // Enriched already, so the rule step leaves the seeded fields alone.
            task.processedAt = clock
            task.rulesAppliedAt = clock
            container.mainContext.insert(task)
        }
        do {
            try container.mainContext.save()
        } catch {
            Logger(subsystem: "com.henning.looseends", category: "App")
                .error("Seeding the now order test tasks failed: \(error, privacy: .public)")
        }
    }

    /// The block "no date" of "Loose ends" for `LooseOrderTests` (#1066), only under `--ui-testing-loose-order` and
    /// only in the in-memory store: "Fenster putzen" (place 1), "Rad flicken" (place 2), "Keller räumen" (no place,
    /// urgent) and "Buch zurückgeben" (no place), in that order, and "Steuer abgeben", due today without a time,
    /// in the block above for the menu of a dated row.
    private static func seedLooseOrderIfAsked(in container: ModelContainer) {
        guard ModelContainerFactory.isUITesting,
              ProcessInfo.processInfo.arguments.contains("--ui-testing-loose-order") else { return }
        let now = Date()
        let seeds: [(title: String, due: Date?, slot: Double?, urgency: Urgency?)] = [
            ("Fenster putzen", nil, 1, nil),
            ("Rad flicken", nil, 2, nil),
            ("Keller räumen", nil, nil, .high),
            ("Buch zurückgeben", nil, nil, nil),
            ("Steuer abgeben", Calendar.current.startOfDay(for: now), nil, nil),
        ]
        for (index, seed) in seeds.enumerated() {
            let task = TaskItem(rawText: seed.title)
            task.title = seed.title
            task.status = .active
            task.dueDate = seed.due
            task.looseSlot = seed.slot
            task.urgency = seed.urgency
            task.capturedAt = now.addingTimeInterval(Double(index - seeds.count) * 60)
            // Enriched already, so the rule step leaves the seeded fields alone.
            task.processedAt = now
            task.rulesAppliedAt = now
            container.mainContext.insert(task)
        }
        do {
            try container.mainContext.save()
        } catch {
            Logger(subsystem: "com.henning.looseends", category: "App")
                .error("Seeding the loose order test tasks failed: \(error, privacy: .public)")
        }
    }

    /// Two monthly series for `OldSeriesTests` (#1014), only under `--ui-testing-old-series` and only in the
    /// in-memory store: "Tabletten bestellen" completed 35 days ago, its round due yesterday (not old), and
    /// "Fenster putzen", its round due 40 days ago, never completed, only moved to tomorrow (old).
    private static func seedOldSeriesIfAsked(in container: ModelContainer) {
        guard ModelContainerFactory.isUITesting,
              ProcessInfo.processInfo.arguments.contains("--ui-testing-old-series") else { return }
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }
        let seeds: [(title: String, anchor: Int, due: Int, completedDaysAgo: Int?)] = [
            ("Tabletten bestellen", -1, -1, 35),
            ("Fenster putzen", -40, 1, nil),
        ]
        for seed in seeds {
            let task = TaskItem(rawText: seed.title)
            task.title = seed.title
            task.status = .active
            task.capturedAt = day(-100)
            task.repeatRule = RepeatRule(frequency: .monthly, anchor: day(seed.anchor))
            task.dueDate = day(seed.due)
            // Enriched already, so the rule step leaves the seeded fields alone.
            task.processedAt = now
            task.rulesAppliedAt = now
            if let daysAgo = seed.completedDaysAgo {
                task.completions = [CompletionRecord(task: task, completedAt: day(-daysAgo),
                                                     dueDateAtCompletion: day(-daysAgo - 1))]
            }
            container.mainContext.insert(task)
        }
        do {
            try container.mainContext.save()
        } catch {
            Logger(subsystem: "com.henning.looseends", category: "App")
                .error("Seeding the old series test tasks failed: \(error, privacy: .public)")
        }
    }

    /// One task changed by a real order from Claude for `ClaudeChangeTests` (#622), only under
    /// `--ui-testing-claude-change` and only in the in-memory store: the order sets the due date to today.
    private static func seedClaudeChangeIfAsked(in container: ModelContainer) {
        guard ModelContainerFactory.isUITesting,
              ProcessInfo.processInfo.arguments.contains("--ui-testing-claude-change") else { return }
        let logger = Logger(subsystem: "com.henning.looseends", category: "App")
        let task = TaskItem(rawText: "Zahnarzt anrufen")
        task.title = "Zahnarzt anrufen"
        task.status = .active
        let now = Date()
        // Enriched already, so rules and model leave it alone and Claude's change stands alone.
        task.processedAt = now
        task.rulesAppliedAt = now
        container.mainContext.insert(task)
        let order = Order(id: UUID(), kind: .setDue, taskID: task.id, expectedStatus: .active,
                          date: now, hasTime: false, expectedDueDate: nil)
        do {
            try container.mainContext.save()
            let result = try OrderExecutor.execute(order, in: container.mainContext, now: now, calendar: .current)
            if result.outcome != .done {
                logger.error("The Claude test order was refused: \(result.reason?.rawValue ?? "-", privacy: .public)")
            }
        } catch {
            logger.error("Seeding the Claude change failed: \(error, privacy: .public)")
        }
    }

    /// The design gallery (#182) asks for dark mode by launch argument: the device-wide switch
    /// from XCUITest did not reach the app on the CI simulator. Nil follows the system.
    private static var uiTestColorScheme: ColorScheme? {
        ProcessInfo.processInfo.arguments.contains("--ui-testing-dark") ? .dark : nil
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(enrichment: enrichment, notifications: notifications, calendar: calendar)
                .environment(calendar)
                .environment(fieldSettings)
                .environment(account)
                .preferredColorScheme(Self.uiTestColorScheme)
                #if os(macOS)
                // The smallest main window (#480): sidebar 220 + a 540 pt page, the detail's 480 fit in it.
                .frame(minWidth: 760, minHeight: 520)
                #endif
        }
        .modelContainer(container)
        #if os(macOS)
        // Said outright, not left to the default: the window takes the content's minimum (#480).
        .windowResizability(.contentMinSize)
        // The start page with its right column needs about 1120 pt (sidebar 220 + page 900, #473); without
        // a size the window opened at 900 x 450 and the column and the sidebar's names were cut (#514).
        .defaultSize(width: 1200, height: 780)
        // The wish above was not always fitted to the screen: on the 1024 pt CI screen the window opened
        // 1200 pt wide (#593). The placement limits it to the visible area and centres it there.
        .defaultWindowPlacement { _, context in
            // App Store pictures need a 16:10 window (#742): 1280 x 800, only under this test argument.
            let storeWindow = ProcessInfo.processInfo.arguments.contains("--ui-testing-store-window")
            let frame = MainWindowPlacement.frame(
                visible: context.defaultDisplay.visibleRect,
                preferred: storeWindow ? CGSize(width: 1280, height: 800) : MainWindowPlacement.preferredSize)
            return WindowPlacement(frame.origin, size: frame.size)
        }
        #endif
        #if os(macOS)
        Settings {
            SettingsView(notifications: notifications)
                .environment(calendar)
                .environment(fieldSettings)
                .environment(account)
                // 640 pt wide like the board (#478); a list has no height of its own, and 512 cut off the last
                // rows. The board's 720 held its six blocks; with the evening and morning rows (#518) and
                // "Fields" (#538) the list set after the board (#573) runs to about 860: 880 where the screen
                // allows, else what the screen leaves (`SettingsView.macWindowHeight`).
                .frame(width: 640, height: SettingsView.macWindowHeight)
                .preferredColorScheme(Self.uiTestColorScheme)
        }
        // Quick capture from the menu bar (#356); the logo's thread, the one exception of the
        // SF Symbols rule (#350, #366).
        MenuBarExtra {
            MenuBarCaptureView(enrichment: enrichment)
                .modelContainer(container)
                .preferredColorScheme(Self.uiTestColorScheme)
        } label: {
            Image(nsImage: MenuBarThreadImage.image)
                .accessibilityLabel("Loose Ends")
        }
        .menuBarExtraStyle(.window)
        #endif
    }
}
