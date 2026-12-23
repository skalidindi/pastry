/// Items queued to paste one after another, in order.
///
/// Example: start with `[A, B, C]`. A goes on the clipboard. Each paste calls `advance()`, which returns B, then C,
/// then `nil` when the stack is used up. Copying while the stack is on calls `append(_:)`.
struct PasteStack {
    private(set) var items: [Clip] = []
    /// Index of the item that's on the clipboard now, ready to paste.
    private(set) var position = 0

    init(items: [Clip] = []) {
        self.items = items
    }

    /// The item ready to paste, or `nil` when nothing is left.
    var current: Clip? { items.indices.contains(position) ? items[position] : nil }

    /// Items left to paste, including the current one.
    var remaining: Int { max(0, items.count - position) }

    var upcoming: [Clip] { Array(items.dropFirst(position)) }

    /// Adds a copied item to the end. Returns `true` if it became the current item, because the stack was empty.
    @discardableResult
    mutating func append(_ clip: Clip) -> Bool {
        let wasEmpty = current == nil
        items.append(clip)
        if wasEmpty { position = items.count - 1 }
        return wasEmpty
    }

    /// Moves past the item that was just pasted and returns the next one, or `nil` when the stack is used up.
    mutating func advance() -> Clip? {
        guard current != nil else { return nil }
        position += 1
        return current
    }
}
