import SwiftUI

@main
struct SolarTermsApp: App {
    @State private var store = CalendarStore()

    init() { ReminderNotifications.activate() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, Locale(identifier: "zh_Hant_TW@hours=h23"))
                .environment(\.calendar, CalendarDay.gregorian)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double(hex >> 16 & 0xff) / 255,
            green: Double(hex >> 8 & 0xff) / 255,
            blue: Double(hex & 0xff) / 255
        )
    }
}

/// 藍色系主題，與 App 圖示同色。
enum Theme {
    static let accent = Color(hex: 0x365F8E)
    static let accentSoft = Color(hex: 0xDCE7F3)
    /// 錯誤與逾期
    static let warning = Color(hex: 0xB3261E)
    static let text = Color(hex: 0x1D2A38)
    static let dim = Color(hex: 0x4C5F74)
    static let faint = Color(hex: 0x6B7B8C)
    static let border = Color(hex: 0xC3D0DE)
    static let pageBackground = Color(hex: 0xE6EDF5)
    static let sectionBackground = Color(hex: 0xF0F4F9)
    static let selectedDay = Color(hex: 0xDCE7F3)
    static let holiday = Color(hex: 0x8F3A12)
    static let holidayBackground = Color(hex: 0xFBDCCB)
    static let termText = Color(hex: 0x6B4A00)
    static let termBackground = Color(hex: 0xFFE7B5)
    static let termTrack = Color(hex: 0x6A8DB5)
    static let termFill = Color(hex: 0xFFD27A)
    static let todo = Color(hex: 0xB04A00)
    static let todoBright = Color(hex: 0xE07A1F)
    static let countdown = Color(hex: 0x74459B)
    static let countdownBright = Color(hex: 0x9A63C4)
    static let reminder = Color(hex: 0x0B6E75)
    static let reminderBright = Color(hex: 0x16939C)
}
