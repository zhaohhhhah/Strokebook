import CoreGraphics

/// Frames in document coordinates. Ink and PDF content always stay in page coordinates.
struct PageGrid {
    static let gap: CGFloat = 32
    static let margin: CGFloat = 40

    let columns: Int
    let frames: [CGRect]
    let size: CGSize

    init(sizes: [CGSize], columns: Int) {
        let n = max(1, columns)
        self.columns = n
        var frames: [CGRect] = []
        frames.reserveCapacity(sizes.count)
        var width: CGFloat = 0
        var y = Self.gap
        // Centre each row independently, including a short last row. Mixed page
        // sizes share a top edge and the tallest page sets the next row's origin.
        for start in stride(from: 0, to: sizes.count, by: n) {
            var x: CGFloat = 0
            var height: CGFloat = 0
            for page in sizes[start..<min(start + n, sizes.count)] {
                frames.append(CGRect(origin: CGPoint(x: x, y: y), size: page))
                x += page.width + Self.gap
                height = max(height, page.height)
            }
            width = max(width, x - Self.gap)
            y += height + Self.gap
        }
        self.size = CGSize(width: width + 2 * Self.margin, height: y)
        for start in stride(from: 0, to: sizes.count, by: n) {
            let end = min(start + n, sizes.count)
            let inset = (size.width - frames[end - 1].maxX) / 2
            for i in start..<end { frames[i].origin.x += inset }
        }
        self.frames = frames
    }

    func destination(from index: Int, by rows: Int) -> Int? {
        guard frames.indices.contains(index) else { return nil }
        let start = (index / columns + rows) * columns
        guard frames.indices.contains(start) else { return nil }
        return min(start + index % columns, frames.count - 1)
    }

    func activePage(in visible: CGRect, keeping current: Int) -> Int? {
        guard !frames.isEmpty, !visible.isEmpty else { return nil }
        // Binary search the row tops so scrolling a long PDF doesn't scan all pages.
        let atEnd = visible.minY > 0 && visible.maxY >= size.height - 1
        let y = atEnd ? size.height : visible.minY + visible.height * 0.35
        var low = 0, high = (frames.count - 1) / columns
        while low < high {
            let mid = (low + high + 1) / 2
            if frames[mid * columns].minY - Self.gap / 2 <= y { low = mid }
            else { high = mid - 1 }
        }
        let start = low * columns
        let row = start..<min(start + columns, frames.count)
        let stillVisible = frames.indices.contains(current) && visible.intersects(frames[current])
        if stillVisible {
            // Several complete rows can fit at once. Don't lose the page the user
            // just wrote on because the viewport moved by a pixel.
            let mid = frames[current].midY
            if row.contains(current) || (columns > 1 && !atEnd && visible.minY <= mid && mid <= visible.maxY) {
                return current
            }
        }
        if let hit = row.first(where: { visible.intersects(frames[$0]) }) { return hit }
        // At high zoom a centred, short row can be completely off to one side.
        if stillVisible { return current }
        var i = start
        while i > 0 && frames[i].minY > visible.minY { i -= columns }
        while i < frames.count && frames[i].minY < visible.maxY {
            if visible.intersects(frames[i]) { return i }
            i += 1
        }
        return nil
    }
}
