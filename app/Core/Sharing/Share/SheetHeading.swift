struct SheetHeading {
    let title: String
    let lead: String

    var blocks: [TextBlock] {
        [
            RootKey.block([.init(key: "class", value: "gap-0")]),
            TextBlock("box", "head", [("class", "gap-2 px-1.5 pt-3")]),
            TextBlock("text", "heading", [("parent", "head"), ("class", "font-heading"), ("value", title)]),
            TextBlock("text", "lead", [("parent", "head"), ("class", "font-subheading text-secondary"), ("value", lead)])
        ]
    }
}
