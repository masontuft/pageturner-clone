import CoreGraphics

/// Pure page arithmetic: how many pages fit on screen and where a turn
/// lands. Page indexes start at zero.
enum ReaderLayout {

    /// One page in portrait, two side by side in landscape.
    static func pagesPerScreen(for size: CGSize) -> Int {
        size.width > size.height ? 2 : 1
    }

    /// The left-hand page of the screen that shows `pageIndex`.
    static func firstPageIndex(showing pageIndex: Int, pagesPerScreen: Int) -> Int {
        pageIndex - (pageIndex % pagesPerScreen)
    }

    /// Where a forward turn lands. Stays put on the last screen.
    static func nextPageIndex(from pageIndex: Int, pagesPerScreen: Int, pageCount: Int) -> Int {
        let candidate: Int = firstPageIndex(showing: pageIndex, pagesPerScreen: pagesPerScreen) + pagesPerScreen
        return candidate < pageCount ? candidate : pageIndex
    }

    /// Where a backward turn lands. Stays put on the first screen.
    static func previousPageIndex(from pageIndex: Int, pagesPerScreen: Int) -> Int {
        let first: Int = firstPageIndex(showing: pageIndex, pagesPerScreen: pagesPerScreen)
        return first == 0 ? pageIndex : first - pagesPerScreen
    }

    /// Sideways distance, in points, before a drag counts as a page swipe.
    static let minimumSwipeDistance: CGFloat = 50

    /// The turn a finished drag asks for. A swipe left goes forward, like
    /// turning a paper page. Short or mostly vertical drags turn nothing.
    static func swipeTurn(for translation: CGSize) -> PageTurnGesture? {
        guard abs(translation.width) >= minimumSwipeDistance,
              abs(translation.width) > abs(translation.height) else { return nil }
        return translation.width < 0 ? .nextPage : .previousPage
    }

    /// The label for the pages on screen, counting from one.
    static func pageLabel(pageIndex: Int, pagesPerScreen: Int, pageCount: Int) -> String {
        let first: Int = firstPageIndex(showing: pageIndex, pagesPerScreen: pagesPerScreen)
        let last: Int = min(first + pagesPerScreen, pageCount)
        if last - first > 1 {
            return "Pages \(first + 1) to \(last) of \(pageCount)"
        }
        return "Page \(first + 1) of \(pageCount)"
    }
}
