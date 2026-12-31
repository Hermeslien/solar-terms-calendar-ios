import SwiftUI

/// 月檢視：節氣進度卡、月曆卡，下方是選取日的安排。
struct MonthPage: View {
    let monthID: Int
    let today: CalendarDay
    let selected: CalendarDay
    let onPick: (CalendarDay) -> Void
    let onAdd: () -> Void
    let onOpen: (CalendarEvent) -> Void
    let onOpenTab: (AppTab) -> Void

    /// 節氣卡依據的日期：選取日在本頁就用選取日，否則用今天或當月 1 日。
    private var referenceDay: CalendarDay {
        if selected.monthID == monthID { return selected }
        return today.monthID == monthID ? today : .firstDay(ofMonthID: monthID)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 12) {
                if let span = Lunar.termSpan(containing: referenceDay) {
                    TermCard(span: span, day: referenceDay)
                }
                monthCard
                if selected.monthID == monthID {
                    VStack(spacing: 0) {
                        selectedLine
                        DayAgenda(day: selected, onOpen: onOpen, onOpenTab: onOpenTab)
                            .padding(.horizontal, -12)
                    }
                }
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }

    private var footer: some View {
        HStack(spacing: 20) {
            Link("隱私權政策", destination: AppLinks.privacy)
            Link("使用說明與支援", destination: AppLinks.support)
        }
        .font(.system(size: 13))
        .tint(Theme.dim)
        .frame(minHeight: 44)
    }

    private var monthCard: some View {
        VStack(spacing: 3) {
            HStack(spacing: 3) {
                ForEach(0..<7, id: \.self) { i in
                    Text(CalendarDay.weekdayNames[i])
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(i == 0 || i == 6 ? Theme.accent : Theme.dim)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 3)
            .accessibilityHidden(true)
            ForEach(CalendarDay.weeks(ofMonthID: monthID), id: \.first) { week in
                HStack(spacing: 3) {
                    ForEach(week) { day in
                        Button { onPick(day) } label: {
                            DayCell(
                                day: day, inMonth: day.monthID == monthID,
                                isToday: day == today, isSelected: day == selected)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(RoundedRectangle(cornerRadius: 18).fill(.white))
    }

    private var selectedLine: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: selected == today
                    ? "今天" : "\(selected.month)月\(selected.day)日 星期\(selected.weekdayName)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.text)
                Text(Lunar.info(for: selected)?.line ?? "")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .tint(Theme.accent)
            .accessibilityLabel("在\(selected.month)月\(selected.day)日新增行程")
        }
        .padding(.leading, 4)
    }
}

/// 目前節氣，以及到下一個節氣的進度。
private struct TermCard: View {
    let span: TermSpan
    let day: CalendarDay

    private var remaining: String {
        let days = span.end.dayNumber - day.dayNumber
        return days == 1 ? "明天\(span.nextName)" : "還有 \(days) 天到\(span.nextName)"
    }

    private var progress: Double {
        Double(day.dayNumber - span.start.dayNumber) / Double(span.end.dayNumber - span.start.dayNumber)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(span.name).font(.system(size: 22, weight: .heavy))
                Spacer()
                Text(verbatim: remaining).font(.system(size: 14, weight: .medium))
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.termTrack)
                    Capsule().fill(Theme.termFill)
                        .frame(width: max(8, geometry.size.width * progress))
                }
            }
            .frame(height: 8)
            HStack {
                Text(verbatim: "\(span.start.month)月\(span.start.day)日")
                Spacer()
                Text(verbatim: "\(span.end.month)月\(span.end.day)日")
            }
            .font(.system(size: 13))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.accent))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("目前節氣\(span.name)，\(remaining)")
    }
}

private struct DayCell: View {
    let day: CalendarDay
    let inMonth: Bool
    let isToday: Bool
    let isSelected: Bool
    @Environment(CalendarStore.self) private var store

    var body: some View {
        let info = Lunar.info(for: day)
        let isHoliday = info?.isHoliday ?? false
        let isTerm = info?.term != nil
        let label = info?.shortSpecial ?? info?.cellLabel ?? " "
        let todoCount = store.openTodoCount(on: day)
        let isStrong = info?.shortSpecial != nil || info?.isLunarMonthStart == true
        VStack(spacing: 1) {
            Text(verbatim: "\(day.day)")
                .font(.system(size: 19, weight: .bold).monospacedDigit())
                .foregroundStyle(numberColor(isHoliday: isHoliday))
            Text(label)
                .font(.system(size: 12, weight: isStrong ? .bold : .regular))
                .foregroundStyle(labelColor(isHoliday: isHoliday, isTerm: isTerm))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(background(isHoliday: isHoliday, isTerm: isTerm))
        }
        .overlay {
            if isSelected, !isToday {
                RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.accent, lineWidth: 2)
            }
        }
        .overlay(alignment: .topTrailing) {
            if todoCount > 0 { TodoBadge(count: todoCount).offset(x: 2, y: -2) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(day.year)年\(day.month)月\(day.day)日 星期\(day.weekdayName)，\(info?.line ?? "")\(isToday ? "，今天" : "")\(store.hasItems(on: day) ? "，有安排" : "")\(todoCount > 0 ? "，\(todoCount) 件待辦" : "")"
        )
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func background(isHoliday: Bool, isTerm: Bool) -> Color {
        if isToday { return Theme.accent }
        let color = isHoliday ? Theme.holidayBackground : isTerm ? Theme.termBackground : Color.clear
        return inMonth ? color : color.opacity(0.5)
    }

    private func numberColor(isHoliday: Bool) -> Color {
        if isToday { return .white }
        if isHoliday { return Theme.holiday }
        if !inMonth { return Theme.faint }
        return day.isWeekend ? Theme.accent : Theme.text
    }

    private func labelColor(isHoliday: Bool, isTerm: Bool) -> Color {
        if isToday { return .white }
        if isHoliday { return Theme.holiday }
        if isTerm { return Theme.termText }
        return inMonth ? Theme.dim : Theme.faint
    }
}

/// 日期右上角的橘色待辦數量。
struct TodoBadge: View {
    let count: Int

    var body: some View {
        Text(verbatim: "\(min(count, 99))")
            .font(.system(size: 11, weight: .bold).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .frame(minWidth: 17, minHeight: 17)
            .background(Capsule().fill(Theme.todo))
            .overlay(Capsule().strokeBorder(.white, lineWidth: 1))
            .fixedSize()
            .accessibilityHidden(true)
    }
}
