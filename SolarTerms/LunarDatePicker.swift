import SwiftUI

/// 日期按鈕：點開附農曆、節氣與節日的月曆。
struct LunarDateButton: View {
    @Binding var day: CalendarDay
    @State private var isPicking = false

    var body: some View {
        Button { isPicking = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar").font(.system(size: 14, weight: .semibold)).accessibilityHidden(true)
                Text(verbatim: "\(day.year)年\(day.month)月\(day.day)日")
                    .font(.system(size: 17).monospacedDigit())
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(Capsule().fill(Color(white: 0.92)))
            .contentShape(Capsule())
        }
        .buttonStyle(.borderless)
        .accessibilityHint("選擇日期")
        .sheet(isPresented: $isPicking) {
            LunarDatePicker(day: $day)
                .presentationDetents([.height(540)])
                .presentationDragIndicator(.visible)
        }
    }
}

/// 表單的一列：名稱、日期按鈕，下方是星期與農曆。
struct LunarDateRow: View {
    let label: String
    @Binding var day: CalendarDay

    var body: some View {
        HStack {
            Text(label)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                LunarDateButton(day: $day)
                Text(verbatim: "週\(day.weekdayName)・\(Lunar.info(for: day)?.line ?? "")")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct LunarDatePicker: View {
    @Binding var day: CalendarDay
    @State private var monthID: Int
    @Environment(\.dismiss) private var dismiss
    private let today = CalendarDay.today

    init(day: Binding<CalendarDay>) {
        _day = day
        _monthID = State(initialValue: day.wrappedValue.monthID)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button("今天") {
                    day = today
                    monthID = today.monthID
                }
                .frame(minHeight: 44)
                Spacer()
                Button("完成") { dismiss() }.fontWeight(.bold).frame(minHeight: 44)
            }
            .font(.system(size: 17))
            HStack(spacing: 0) {
                arrow("chevron.left.2", label: "上一年", months: -12)
                arrow("chevron.left", label: "上個月", months: -1)
                Spacer(minLength: 0)
                Text(verbatim: "\(monthID / 12)年\(monthID % 12 + 1)月")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                arrow("chevron.right", label: "下個月", months: 1)
                arrow("chevron.right.2", label: "下一年", months: 12)
            }
            HStack(spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(CalendarDay.weekdayNames[i])
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            VStack(spacing: 2) {
                ForEach(CalendarDay.weeks(ofMonthID: monthID), id: \.first) { week in
                    HStack(spacing: 2) {
                        ForEach(week) { cell($0) }
                    }
                }
            }
            Text(verbatim: "\(day.shortText)・\(Lunar.info(for: day)?.line ?? "")")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .tint(Theme.accent)
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .background(Color.white.ignoresSafeArea())
    }

    private func arrow(_ symbol: String, label: String, months: Int) -> some View {
        Button { monthID += months } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .disabled(!CalendarDay.supportedMonths.contains(monthID + months))
        .accessibilityLabel(label)
    }

    /// 日期下方小字：有節日或節氣時顯示短名，否則顯示農曆日。
    private func special(_ info: DayInfo?) -> String? {
        guard let name = info?.specials.first else { return nil }
        return name.hasSuffix("紀念日") ? String(name.dropLast(3)) : name
    }

    private func color(_ info: DayInfo?, isSelected: Bool, plain: Color) -> Color {
        if isSelected { return .white }
        return info?.isHoliday == true ? Theme.holiday : plain
    }

    private func cell(_ date: CalendarDay) -> some View {
        let info = Lunar.info(for: date)
        let name = special(info)
        let isSelected = date == day
        let inMonth = date.monthID == monthID
        return Button {
            day = date
            monthID = date.monthID
        } label: {
            VStack(spacing: 0) {
                Text(verbatim: "\(date.day)")
                    .font(.system(size: 18, weight: .semibold).monospacedDigit())
                    .foregroundStyle(color(info, isSelected: isSelected, plain: Theme.text))
                Text(name ?? info?.cellLabel ?? " ")
                    .font(.system(size: 11, weight: name == nil ? .regular : .bold))
                    .foregroundStyle(color(
                        info, isSelected: isSelected, plain: info?.term == nil ? Theme.dim : Theme.termText))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(RoundedRectangle(cornerRadius: 10).fill(isSelected ? Theme.accent : Color.clear))
            .overlay {
                if date == today, !isSelected {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent, lineWidth: 1.5)
                }
            }
            .opacity(inMonth || isSelected ? 1 : 0.55)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!date.isSupported)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(date.year)年\(date.month)月\(date.day)日 星期\(date.weekdayName)，\(info?.line ?? "")")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
