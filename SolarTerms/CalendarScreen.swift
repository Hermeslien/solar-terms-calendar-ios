import SwiftUI

enum CalendarMode: String, CaseIterable, Identifiable {
    case day = "日", week = "週", month = "月", year = "年"

    var id: Self { self }
    /// 「上／下」按鈕的單位。
    var stepName: String { self == .day ? "一天" : self == .week ? "一週" : self == .month ? "個月" : "一年" }
}

struct CalendarScreen: View {
    let today: CalendarDay
    @Binding var selected: CalendarDay
    let onOpenTab: (AppTab) -> Void

    @Environment(CalendarStore.self) private var store
    @State private var mode = CalendarMode.month
    @State private var isSearching = false
    @State private var query = ""
    @State private var editing: CalendarEvent?
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if isSearching {
                searchBar
                Divider()
                SearchResults(query: query, results: store.searchEvents(query)) { event in
                    closeSearch()
                    select(event.day)
                    editing = event
                }
            } else {
                header
                if mode == .month {
                    content
                } else {
                    VStack(spacing: 0) { content }
                        .padding(.top, 14)
                        .background {
                            UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18)
                                .fill(.white)
                                .ignoresSafeArea(edges: .bottom)
                        }
                }
            }
        }
        .background(Theme.pageBackground.ignoresSafeArea())
        .sheet(item: $editing) { event in
            EventForm(event: event) { saved in
                // 行程改到別天時跟過去；仍出現在目前日期（如每日重複）就不動。
                if !saved.occurs(on: selected) { select(saved.day) }
            }
        }
    }

    // MARK: 標題列

    private var header: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: title)
                        .font(.system(size: 26, weight: .heavy))
                        .foregroundStyle(Theme.text)
                        .fixedSize()
                    Text(verbatim: subtitle)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if selected != today {
                    Button("今天") { select(today) }
                        .font(.system(size: 16, weight: .semibold))
                        .fixedSize()
                        .frame(height: 44)
                        .padding(.trailing, 4)
                }
                iconButton("magnifyingglass", label: "搜尋行程") {
                    isSearching = true
                    searchFocused = true
                }
                iconButton("plus", label: "新增行程") { addEvent() }
            }
            HStack(spacing: 4) {
                Picker("檢視方式", selection: $mode) {
                    ForEach(CalendarMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                iconButton("chevron.left", label: "上" + mode.stepName) { select(stepped(-1)) }
                    .disabled(!stepped(-1).isSupported)
                iconButton("chevron.right", label: "下" + mode.stepName) { select(stepped(1)) }
                    .disabled(!stepped(1).isSupported)
            }
        }
        .tint(Theme.accent)
        .padding(.leading, 20)
        .padding(.trailing, 8)
        .padding(.bottom, 6)
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private var title: String {
        switch mode {
        case .year: "\(selected.year)年"
        case .day: "\(selected.month)月\(selected.day)日"
        case .week, .month: "\(selected.month)月"
        }
    }

    private var subtitle: String {
        switch mode {
        case .day:
            return ["星期" + selected.weekdayName, Lunar.info(for: selected)?.lunarFull]
                .compactMap { $0 }.joined(separator: "・")
        case .week:
            let start = selected.weekStart, end = start.adding(days: 6)
            return "\(start.month)月\(start.day)日 – \(end.month)月\(end.day)日"
        case .month:
            return (["\(selected.year)"] + [Lunar.ganzhiYear(of: selected).map { $0 + "年" }].compactMap { $0 })
                .joined(separator: "・")
        case .year:
            // 以年中判斷，避開年初仍屬前一個農曆年的日子。
            return Lunar.ganzhiYear(of: CalendarDay(year: selected.year, month: 7, day: 1)).map { $0 + "年" } ?? ""
        }
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.dim)
                TextField("搜尋", text: $query)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .accessibilityLabel("搜尋行程")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.faint)
                    }
                    .accessibilityLabel("清除搜尋")
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 38)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
            Button("取消", action: closeSearch).tint(Theme.accent)
        }
        .font(.system(size: 17))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .onAppear { searchFocused = true }
    }

    private func closeSearch() {
        searchFocused = false
        isSearching = false
        query = ""
    }

    // MARK: 四種檢視

    @ViewBuilder private var content: some View {
        switch mode {
        case .day:
            WeekStrip(selected: selected, today: today, onPick: select)
            Divider()
            Pager(bounds: CalendarDay.supportedDays, current: Binding(
                get: { selected.dayNumber },
                set: { select(CalendarDay(dayNumber: $0)) }
            )) { id in
                let day = CalendarDay(dayNumber: id)
                DayPage(day: day, isToday: day == today, onOpen: { editing = $0 }) { time in
                    addEvent(on: day, time: time)
                }
            }
        case .week:
            Pager(bounds: weekBounds, current: Binding(
                get: { selected.weekID },
                set: { select(selected.adding(days: ($0 - selected.weekID) * 7)) }
            )) { id in
                WeekPage(weekID: id, today: today, onPickDay: { day in
                    select(day)
                    mode = .day
                }, onOpen: { editing = $0 })
            }
        case .month:
            Pager(bounds: CalendarDay.supportedMonths, current: Binding(
                get: { selected.monthID },
                // 換月後，選取日跟著移到該月（本月選今天，其他月選 1 日）。
                set: { select(today.monthID == $0 ? today : .firstDay(ofMonthID: $0)) }
            )) { id in
                MonthPage(
                    monthID: id, today: today, selected: selected, onPick: select,
                    onAdd: { addEvent() }, onOpen: { editing = $0 }, onOpenTab: onOpenTab
                )
            }
        case .year:
            Pager(bounds: 1901..<2101, current: Binding(
                get: { selected.year },
                set: { select(selected.adding(months: ($0 - selected.year) * 12)) }
            )) { year in
                YearPage(year: year, today: today) { monthID in
                    select(today.monthID == monthID ? today : .firstDay(ofMonthID: monthID))
                    mode = .month
                }
            }
        }
    }

    private var weekBounds: Range<Int> {
        CalendarDay(dayNumber: CalendarDay.supportedDays.lowerBound).weekID
            ..< CalendarDay(dayNumber: CalendarDay.supportedDays.upperBound - 1).weekID + 1
    }

    // MARK: 動作

    private func stepped(_ direction: Int) -> CalendarDay {
        switch mode {
        case .day: selected.adding(days: direction)
        case .week: selected.adding(days: direction * 7)
        case .month: selected.adding(months: direction)
        case .year: selected.adding(months: direction * 12)
        }
    }

    private func select(_ day: CalendarDay) {
        let range = CalendarDay.supportedDays
        selected = CalendarDay(dayNumber: min(max(day.dayNumber, range.lowerBound), range.upperBound - 1))
    }

    private func addEvent(on day: CalendarDay? = nil, time: Int? = nil) {
        editing = CalendarEvent(title: "", day: day ?? selected, time: time)
    }
}
