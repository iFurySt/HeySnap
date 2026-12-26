import AppKit

@main
struct QuickMarkupPropertyBarLayoutTests {
    static func main() throws {
        let layout = QuickMarkupPropertyBarLayout(sizeCount: AnnotationDefaults.quickMarkupLineWidths.count)
        let bar = CGRect(origin: CGPoint(x: 16, y: 16), size: layout.size)
        precondition(layout.size.width == 298, "Three sizes must not reserve space for a fourth")
        for index in 0..<3 {
            let item = layout.itemRect(at: index, in: bar)
            precondition(bar.contains(item), "Every visible size must fit inside the bar")
            precondition(layout.sizeIndex(at: CGPoint(x: item.midX, y: item.midY), in: bar) == index)
        }
        precondition(layout.sizeIndex(at: CGPoint(x: bar.minX + 308, y: bar.midY), in: bar) == nil, "Phantom fourth size must not be clickable")
        precondition(layout.sizeIndex(at: CGPoint(x: bar.maxX - 2, y: bar.midY), in: bar) == nil, "Trailing padding must not select the last size")
        precondition(layout.sizeIndex(at: CGPoint(x: bar.minX + 196, y: bar.midY), in: bar) == nil, "Separator gap must not select the first size")
        let textLayout = QuickMarkupPropertyBarLayout(sizeCount: 4)
        precondition(textLayout.sizeIndex(at: CGPoint(x: 308, y: 21), in: CGRect(origin: .zero, size: textLayout.size)) == 3, "Text must retain its fourth font size")

        let textBar = CGRect(x: 8, y: 8, width: 330, height: 76)
        for filled in [false, true] {
            let cell = QuickMarkupPropertyBarLayout.textStyleRect(filled: filled, in: textBar)
            precondition(QuickMarkupPropertyBarLayout.textStyle(at: CGPoint(x: cell.midX, y: cell.midY), in: textBar) == filled)
            precondition(QuickMarkupPropertyBarLayout.textStyle(at: CGPoint(x: cell.midX, y: textBar.maxY - 10), in: textBar) == nil)
        }
        for index in QuickMarkupPropertyBarLayout.swatches.indices {
            let center = QuickMarkupPropertyBarLayout.swatchCenter(at: index, in: bar)
            precondition(QuickMarkupPropertyBarLayout.swatchIndex(at: center, in: bar) == index)
        }
        let gap = CGPoint(x: bar.minX + 190, y: bar.midY)
        precondition(QuickMarkupPropertyBarLayout.swatchIndex(at: gap, in: bar) == nil)
        let center = QuickMarkupPropertyBarLayout.swatchCenter(at: 0, in: bar)
        let check = QuickMarkupPropertyBarIcons.colorCheckmark(centeredAt: center)
        precondition(abs(check.bounds.midX - center.x) < 0.001 && abs(check.bounds.midY - center.y) < 0.001, "Checkmark must be centered on both axes")
        precondition(check.bounds.width + check.lineWidth < 10 && check.bounds.height + check.lineWidth < 10, "Checkmark must leave padding in the 16-point swatch")

        print("Quick markup controls passed: three size hit boxes, no phantom size, four text sizes, smaller centered checkmark.")
    }
}
