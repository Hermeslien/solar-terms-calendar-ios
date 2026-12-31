import SwiftUI

// MARK: 日檢視

/// 日檢視上方的一週日期列。
struct WeekStrip: View {
    let selected: CalendarDay
    let today: CalendarDay
    let onPick: (CalendarDay) -> Void
    @Environment(CalendarStore.self) private var store

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { offset in
                let day = selected.weekStart.adding(days: offset)
                Button { onPick(day) } label: { cell(day) }
                    .buttonStyle(.plain)
                    .disabled(!day.isSupported)
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
    }

    private func cell(_ day: CalendarDay) -> some View {
        let info = Lunar.info(for: day)
        let isToday = day == today, isSelected = day == selected
        let todoCount = store.openTodoCount(on: day)
        let base = info?.isHoliday == true ? Theme.holiday : day.isWeekend ? Theme.dim : Theme.text
        return VStack(spacing: 3) {
            Text("週" + day.weekdayName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isToday ? Theme.accent : Theme.dim)
            Text(verbatim: "\(day.day)")
                .font(.system(size: 17, weight: isToday || isSelected ? .semibold : .regular).monospacedDigit())
                .foregroundStyle(isToday && isSelected ? .white : isToday ? Theme.accent : base)
                .frame(width: 34, height: 34)
                .background {
                    if isSelected { Circle().fill(isToday ? Theme.accent : Theme.selectedDay) }
                }
                .overlay(alignment: .topTrailing) {
                    if todoCount > 0 { TodoBadge(count: todoCount).offset(x: 5, y: -3) }
                }
            Text(info?.shortSpecial ?? info?.cellLabel ?? " ").font(.system(size: 11)).lineLimit(1).foregroundStyle(base)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.month)月\(day.day)日 星期\(day.weekdayName)\(isToday ? "，今天" : "")\(todoCount > 0 ? "，\(todoCount) 件待辦" : "")")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct DayPage: View {
    let day: CalendarDay
    let isToday: Bool
    let onOpen: (CalendarEvent) -> Void
    let onAdd: (_ time: Int) -> Void
    @Environment(CalendarStore.self) private var store

    private static let hourHeight: CGFloat = 52
    private static let gutter: CGFloat = 60
    private static let topInset: CGFloat = 10

    var body: some View {
        let events = store.events(on: day)
        let allDay = events.filter { $0.time == nil }
        VStack(spacing: 0) {
            if !allDay.isEmpty {
                allDaySection(allDay)
                Divider()
            }
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    timeline(events.filter { $0.time != nil })
                }
                .onAppear {
                    // 今天從現在前一小時開始，其他日期從早上 7 點開始。
                    let hour = isToday ? max(0, ClockTime.minutes(of: Date()) / 60 - 1) : 7
                    proxy.scrollTo(hour, anchor: .top)
                }
            }
        }
    }

    private func allDaySection(_ events: [CalendarEvent]) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("全天")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.dim)
                .frame(width: Self.gutter - 8, alignment: .trailing)
                .padding(.top, 6)
            // 全天行程過多時在區塊內捲動，不擠掉時間軸。
            ViewThatFits(in: .vertical) {
                allDayList(events)
                ScrollView { allDayList(events) }
            }
            .frame(maxHeight: 132)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.trailing, 12)
        .padding(.vertical, 6)
    }

    private func allDayList(_ events: [CalendarEvent]) -> some View {
        VStack(spacing: 4) {
            ForEach(events) { event in
                Button { onOpen(event) } label: {
                    EventBlock(event: event).frame(height: 28)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func timeline(_ events: [CalendarEvent]) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { hour in
                Button { onAdd(hour * 60) } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Text(ClockTime.text(hour * 60))
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundStyle(Theme.dim)
                            .frame(width: Self.gutter - 8, height: 14, alignment: .trailing)
                            .offset(y: -7)
                        Rectangle().fill(Theme.border.opacity(0.6)).frame(height: 0.5)
                    }
                    .frame(height: Self.hourHeight, alignment: .top)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("在\(ClockTime.text(hour * 60))新增行程")
                .id(hour)
            }
        }
        .overlay(alignment: .top) { eventBlocks(events) }
        .overlay(alignment: .top) { if isToday { nowLine } }
        .padding(.top, Self.topInset)
        .padding(.bottom, 20)
    }

    private func eventBlocks(_ events: [CalendarEvent]) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width - Self.gutter - 12
            ForEach(Self.columns(events), id: \.event.id) { slot in
                let columnWidth = width / CGFloat(slot.count)
                let span = Self.span(slot.event)
                let y = CGFloat(span.lowerBound) / 60 * Self.hourHeight
                let height = CGFloat(span.count) / 60 * Self.hourHeight - 3
                Button { onOpen(slot.event) } label: { EventBlock(event: slot.event, isCompact: height < 40) }
                    .buttonStyle(.plain)
                    .frame(width: max(0, columnWidth - 2), height: height)
                    .offset(x: Self.gutter + columnWidth * CGFloat(slot.column), y: y + 1.5)
            }
        }
    }

    private struct Slot {
        let event: CalendarEvent
        let column: Int
        var count = 1
    }

    /// 時間軸上佔用的分鐘範圍：沒有結束時間以一小時計，最短半小時；深夜行程往上收，不超出當天。
    private static func span(_ event: CalendarEvent) -> Range<Int> {
        let time = event.time!
        let length = max((event.endTime ?? time + 60) - time, 30)
        let start = min(time, 24 * 60 - length)
        return start..<start + length
    }

    /// 時段重疊的行程並排。
    private static func columns(_ events: [CalendarEvent]) -> [Slot] {
        var result: [Slot] = []
        var group: [Slot] = []
        var columnEnds: [Int] = []
        func flush() {
            result += group.map { Slot(event: $0.event, column: $0.column, count: columnEnds.count) }
            group = []
            columnEnds = []
        }
        let sorted = events.sorted { (Self.span($0).lowerBound, $0.id) < (Self.span($1).lowerBound, $1.id) }
        for event in sorted {
            let span = Self.span(event)
            if columnEnds.allSatisfy({ $0 <= span.lowerBound }) { flush() }
            let column = columnEnds.firstIndex { $0 <= span.lowerBound } ?? columnEnds.count
            if column == columnEnds.count { columnEnds.append(0) }
            columnEnds[column] = span.upperBound
            group.append(Slot(event: event, column: column))
        }
        flush()
        return result
    }

    private var nowLine: some View {
        TimelineView(.everyMinute) { context in
            let minutes = ClockTime.minutes(of: context.date)
            HStack(spacing: 0) {
                Text(ClockTime.text(minutes))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Theme.accent))
                    .frame(width: Self.gutter, alignment: .trailing)
                Rectangle().fill(Theme.accent).frame(height: 1.5)
            }
            .frame(height: 16)
            .offset(y: CGFloat(minutes) / 60 * Self.hourHeight - 8)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 日檢視的淺藍行程方塊。
private struct EventBlock: View {
    let event: CalendarEvent
    /// 較短的行程只有一行的高度，標題與時間同列。
    var isCompact = false

    var body: some View {
        let layout = isCompact
            ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 1))
        layout {
            HStack(spacing: 5) {
                Text(verbatim: event.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                if event.isRepeating {
                    Image(systemName: "repeat").font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.dim)
                        .accessibilityLabel(event.repeats.title + "重複")
                }
                if event.hasAlert {
                    Image(systemName: "bell.fill").font(.system(size: 10))
                        .foregroundStyle(Theme.dim)
                        .accessibilityLabel("有提示")
                }
            }
            if let timeText = event.timeText {
                Text(verbatim: ([timeText] + [event.location].compactMap { $0 }).joined(separator: " · "))
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(Theme.text)
        .padding(.leading, 11)
        .padding(.trailing, 6)
        .padding(.vertical, isCompact ? 2 : 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: event.time == nil || isCompact ? .leading : .topLeading)
        .background(Theme.accentSoft)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .contentShape(Rectangle())
    }
}

// MARK: 週檢視

struct WeekPage: View {
    let weekID: Int
    let today: CalendarDay
    let onPickDay: (CalendarDay) -> Void
    let onOpen: (CalendarEvent) -> Void
    @Environment(CalendarStore.self) private var store

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { offset in
                    section(CalendarDay.firstDay(ofWeekID: weekID).adding(days: offset))
                }
            }
        }
    }

    @ViewBuilder private func section(_ day: CalendarDay) -> some View {
        let events = store.events(on: day)
        let info = Lunar.info(for: day)
        let isToday = day == today
        Button { onPickDay(day) } label: {
            HStack(spacing: 10) {
                Text(verbatim: "\(day.day)")
                    .font(.system(size: 16, weight: .semibold).monospacedDigit())
                    .foregroundStyle(isToday ? .white : info?.isHoliday == true ? Theme.holiday : Theme.text)
                    .frame(width: 30, height: 30)
                    .background { if isToday { Circle().fill(Theme.accent) } }
                Text("星期\(day.weekdayName)\(isToday ? " · 今天" : "")")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isToday ? Theme.accent : Theme.text)
                    .fixedSize()
                Spacer(minLength: 4)
                Text(info?.line ?? "\(day.month)月")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Theme.sectionBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("查看當天")
        if events.isEmpty {
            Text("無行程")
                .font(.system(size: 13))
                .foregroundStyle(Theme.dim)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 56)
                .padding(.vertical, 11)
        } else {
            ForEach(events) { event in
                EventRow(event: event) { onOpen(event) }
                if event.id != events.last?.id { Divider().padding(.leading, 80) }
            }
        }
    }
}

// MARK: 年檢視

struct YearPage: View {
    let year: Int
    let today: CalendarDay
    let onPickMonth: (_ monthID: Int) -> Void

    var body: some View {
        ScrollView(.vertical) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 20) {
                ForEach(1...12, id: \.self) { month in
                    let id = year * 12 + month - 1
                    Button { onPickMonth(id) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: "\(month)月")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(today.monthID == id ? Theme.accent : Theme.text)
                            MiniMonth(monthID: id, today: today)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("查看\(String(year))年\(month)月")
                    .accessibilityAddTraits(.isButton)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }
}

/// 年檢視的小月曆；整塊以 Canvas 繪製，避免一頁產生數百個文字元件。
private struct MiniMonth: View {
    let monthID: Int
    let today: CalendarDay

    private static let rowHeight: CGFloat = 17

    var body: some View {
        Canvas { context, size in
            let column = size.width / 7
            func center(_ x: Int, _ row: Int) -> CGPoint {
                CGPoint(x: (CGFloat(x) + 0.5) * column, y: (CGFloat(row) + 0.5) * Self.rowHeight)
            }
            for i in 0..<7 {
                context.draw(
                    Text(CalendarDay.weekdayNames[i]).font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.dim),
                    at: center(i, 0))
            }
            for (row, week) in CalendarDay.weeks(ofMonthID: monthID).enumerated() {
                for (x, day) in week.enumerated() where day.monthID == monthID {
                    let point = center(x, row + 1)
                    let isToday = day == today
                    if isToday {
                        context.fill(
                            Path(ellipseIn: CGRect(x: point.x - 8, y: point.y - 8, width: 16, height: 16)),
                            with: .color(Theme.accent))
                    }
                    context.draw(
                        Text(verbatim: "\(day.day)")
                            .font(.system(size: 10.5, weight: isToday ? .semibold : .regular).monospacedDigit())
                            .foregroundStyle(isToday ? .white : day.isWeekend ? Theme.dim : Theme.text),
                        at: point)
                }
            }
        }
        .frame(height: Self.rowHeight * 7)
    }
}
