import SwiftUI

/// 左右滑動翻頁，每頁以整數編號（日、週、月或年）。
/// 只在目前頁前後一段範圍內建立捲動內容：範圍過大時座標精度不足，翻頁會抖動。
struct Pager<Page: View>: View {
    private let bounds: Range<Int>
    @Binding private var current: Int
    private let page: (Int) -> Page

    @State private var anchor: Int
    @State private var position: Int?

    init(bounds: Range<Int>, current: Binding<Int>, @ViewBuilder page: @escaping (Int) -> Page) {
        self.bounds = bounds
        _current = current
        self.page = page
        _anchor = State(initialValue: current.wrappedValue)
        _position = State(initialValue: current.wrappedValue)
    }

    private var window: Range<Int> { (anchor - 1_000..<anchor + 1_001).clamped(to: bounds) }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(window, id: \.self) { id in
                    page(id).containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $position)
        .scrollIndicators(.hidden)
        .id(anchor)
        .onChange(of: position) { _, new in
            if let new, new != current { current = new }
        }
        .onChange(of: current) { _, new in
            guard new != position else { return }
            guard window.contains(new) else {
                anchor = new
                position = new
                return
            }
            // 相鄰頁滑動；跨多頁直接跳，避免途經大量頁面。
            withAnimation(abs(new - (position ?? new)) == 1 ? .easeInOut(duration: 0.3) : nil) {
                position = new
            }
        }
    }
}
