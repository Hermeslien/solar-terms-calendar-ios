import SwiftUI

enum AppTab: Hashable {
    case calendar, todo, countdown, reminder

    var color: Color {
        switch self {
        case .calendar: Theme.accent
        case .todo: Theme.todo
        case .countdown: Theme.countdown
        case .reminder: Theme.reminder
        }
    }
}

struct RootView: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = AppTab.calendar
    @State private var today: CalendarDay
    @State private var selected: CalendarDay

    init() {
        let today = CalendarDay.today
        _today = State(initialValue: today)
        _selected = State(initialValue: today)
    }

    /// 已在行事曆時再點一次行事曆 tab：回到今天。
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { tab },
            set: { new in
                if new == .calendar, tab == .calendar {
                    refreshToday()
                    selected = today
                }
                tab = new
            }
        )
    }

    var body: some View {
        @Bindable var store = store
        TabView(selection: tabSelection) {
            CalendarScreen(today: today, selected: $selected, onOpenTab: { tab = $0 })
                .tabItem {
                    Label {
                        Text("行事曆")
                    } icon: {
                        Image(uiImage: TodayIcon.image(for: today)).renderingMode(.original)
                    }
                    .accessibilityLabel("行事曆，今天星期\(today.weekdayName)\(today.day)日")
                }
                .tag(AppTab.calendar)
            TodoScreen(today: today)
                .tabItem { Label("待辦", systemImage: "list.bullet") }
                .badge(store.openTodoCount)
                .tag(AppTab.todo)
            CountdownScreen(today: today)
                .tabItem { Label("倒數", systemImage: "hourglass") }
                .tag(AppTab.countdown)
            ReminderScreen(today: today)
                .tabItem { Label("提醒", systemImage: "bell") }
                .badge(store.openReminderCount)
                .tag(AppTab.reminder)
        }
        .tint(tab.color)
        .alert("行事曆", isPresented: Binding(
            get: { store.problem != nil }, set: { if !$0 { store.problem = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(store.problem ?? "")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                refreshToday()
                store.syncNotifications()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
                .receive(on: DispatchQueue.main)
        ) { _ in refreshToday() }
        .onReceive(
            NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
        ) { _ in refreshToday() }
    }

    private func refreshToday() {
        let now = CalendarDay.today
        guard now != today else { return }
        // 正在看「今天」就跟著換日；特意選的其他日期不動。
        if selected == today { selected = now }
        today = now
    }
}

/// 行事曆 tab 的今日日曆：藍色上蓋、白色紙頁與日期，國定假日的數字用假日色。
@MainActor
enum TodayIcon {
    private static var cached: (day: CalendarDay, image: UIImage)?

    static func image(for today: CalendarDay) -> UIImage {
        if let cached, cached.day == today { return cached.image }
        let isHoliday = Lunar.info(for: today)?.isHoliday ?? false
        let size = CGSize(width: 28, height: 28)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let page = UIBezierPath(
                roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), cornerRadius: 6)
            UIColor.white.setFill()
            page.fill()
            context.cgContext.saveGState()
            page.addClip()
            UIColor(Theme.accent).setFill()
            context.fill(CGRect(x: 0, y: 0, width: size.width, height: 8))
            context.cgContext.restoreGState()
            UIColor(Theme.accent).setStroke()
            page.lineWidth = 1.5
            page.stroke()

            let text = NSAttributedString(string: "\(today.day)", attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .bold),
                .foregroundColor: UIColor(isHoliday ? Theme.holiday : Theme.text),
            ])
            let box = text.size()
            text.draw(at: CGPoint(x: (size.width - box.width) / 2, y: 17.5 - box.height / 2))
        }.withRenderingMode(.alwaysOriginal)
        cached = (today, image)
        return image
    }
}
