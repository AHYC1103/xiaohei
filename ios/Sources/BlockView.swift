import SwiftUI
import Markdown

// SwiftUI.Text 与 Markdown.Text 同名，这里统一指 SwiftUI 的
private typealias Text = SwiftUI.Text

/// 把 Markdown 的块画出来。支持标题、段落、嵌套列表、任务列表、引用/告示、
/// 表格、代码块、分割线、图片，以及行内粗体/斜体/删除线/代码/链接/公式。
struct BlockView: View {
    let block: Markup
    let resolveImage: (String) -> URL?

    var body: some View {
        switch block {
        case let h as Heading:
            InlineTextView(children: h.children, size: headingSize(h.level), weight: .bold)
                .padding(.top, h.level <= 2 ? 14 : 8)

        case let p as Paragraph:
            paragraphView(p)

        case let list as UnorderedList:
            MarkdownListView(list: list, ordered: false, start: 1, resolveImage: resolveImage)

        case let list as OrderedList:
            MarkdownListView(list: list, ordered: true, start: Int(list.startIndex), resolveImage: resolveImage)

        case let code as CodeBlock:
            MarkdownCodeView(code: code.code, language: code.language)

        case let quote as BlockQuote:
            MarkdownQuoteView(quote: quote, resolveImage: resolveImage)

        case let table as Markdown.Table:
            MarkdownTableView(table: table)

        case let directive as BlockDirective:
            VStack(alignment: .leading, spacing: 8) {
                Text(directive.name)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                ForEach(Array(directive.children.enumerated()), id: \.offset) { _, child in
                    BlockView(block: child, resolveImage: resolveImage)
                }
            }
            .padding(.leading, 12)
            .overlay(alignment: .leading) {
                Rectangle().fill(Theme.separator).frame(width: 2)
            }

        case let html as HTMLBlock:
            Text(html.rawHTML)
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(Theme.secondaryText)

        case is ThematicBreak:
            Rectangle().fill(Theme.separator).frame(height: 1).padding(.vertical, 10)

        default:
            EmptyView()
        }
    }

    private func headingSize(_ level: Int) -> CGFloat {
        switch level {
        case 1: return 24
        case 2: return 21
        case 3: return 18
        default: return 16
        }
    }

    @ViewBuilder
    private func paragraphView(_ p: Paragraph) -> some View {
        if let image = singleImage(in: p) {
            imageView(image)
        } else if let latex = displayMath(in: p) {
            MathBlockView(latex: latex)
        } else {
            InlineTextView(children: p.children, size: 16)
        }
    }

    private func singleImage(in p: Paragraph) -> Markdown.Image? {
        let kids = Array(p.children)
        guard kids.count == 1, let img = kids[0] as? Markdown.Image else { return nil }
        return img
    }

    /// 段落本身就是一整块公式：`$$…$$` 或 `\[…\]`（可跨行）
    private func displayMath(in p: Paragraph) -> String? {
        let s = p.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("$$"), s.hasSuffix("$$"), s.count > 4 {
            return String(s.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if s.hasPrefix("\\["), s.hasSuffix("\\]"), s.count > 4 {
            return String(s.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    @ViewBuilder
    private func imageView(_ image: Markdown.Image) -> some View {
        AsyncImage(url: resolveImage(image.source ?? "")) { phase in
            switch phase {
            case .success(let img):
                img.resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 12))
            case .failure:
                emptyImageNote(image.title ?? image.source ?? "")
            default:
                RoundedRectangle(cornerRadius: 12)
                    .fill(Theme.surface)
                    .frame(height: 160)
                    .overlay(ProgressView())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private func emptyImageNote(_ alt: String) -> some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Theme.surface)
            .frame(height: 120)
            .overlay(Text(alt.isEmpty ? "图片未加载" : alt)
                .font(.footnote).foregroundStyle(Theme.secondaryText))
    }
}

// MARK: - 标题 / 段落文字

private struct InlineTextView: View {
    let children: [Markup]
    let size: CGFloat
    var weight: Font.Weight = .regular

    init(children: some Sequence<Markup>, size: CGFloat, weight: Font.Weight = .regular) {
        self.children = Array(children)
        self.size = size
        self.weight = weight
    }

    var body: some View {
        Text(InlineRenderer.render(children, size: size, weight: weight))
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - 列表

private struct MarkdownListView: View {
    let items: [ListItem]
    let ordered: Bool
    let start: Int
    let resolveImage: (String) -> URL?

    init(list: UnorderedList, ordered: Bool, start: Int, resolveImage: @escaping (String) -> URL?) {
        self.items = Array(list.listItems)
        self.ordered = ordered
        self.start = start
        self.resolveImage = resolveImage
    }

    init(list: OrderedList, ordered: Bool, start: Int, resolveImage: @escaping (String) -> URL?) {
        self.items = Array(list.listItems)
        self.ordered = ordered
        self.start = start
        self.resolveImage = resolveImage
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                HStack(alignment: .top, spacing: 8) {
                    marker(for: item, index: idx)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(item.children.enumerated()), id: \.offset) { _, child in
                            BlockView(block: child, resolveImage: resolveImage)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func marker(for item: ListItem, index: Int) -> some View {
        if let checkbox = item.checkbox {
            Image(systemName: checkbox == .checked ? "checkmark.square.fill" : "square")
                .font(.system(size: 15))
                .foregroundStyle(checkbox == .checked ? Theme.pink : Theme.secondaryText)
                .frame(width: 20, alignment: .leading)
        } else if ordered {
            Text("\(start + index).")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .frame(minWidth: 18, alignment: .trailing)
        } else {
            Text("•")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 14, alignment: .leading)
        }
    }
}

// MARK: - 代码块 / 公式块

private struct MarkdownCodeView: View {
    let code: String
    let language: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let lang = language?.trimmingCharacters(in: .whitespaces), !lang.isEmpty {
                Text(lang.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 14)
                    .padding(.top, language == nil ? 14 : 0)
                    .padding(.bottom, 12)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Theme.separator, lineWidth: 1)
        )
    }
}

private struct MathBlockView: View {
    let latex: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("公式")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                Text(latex)
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.pink).frame(width: 3)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 引用与 GitHub 告示

private struct MarkdownQuoteView: View {
    let quote: BlockQuote
    let resolveImage: (String) -> URL?

    private var children: [Markup] { Array(quote.children) }

    var body: some View {
        if let alert = alertInfo {
            VStack(alignment: .leading, spacing: 6) {
                Label(alert.title, systemImage: alert.icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(alert.color)
                Text(InlineRenderer.renderPlain(alert.firstText, size: 15))
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(Array(alert.rest.enumerated()), id: \.offset) { _, child in
                    BlockView(block: child, resolveImage: resolveImage)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alert.color.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(alignment: .leading) {
                Rectangle().fill(alert.color).frame(width: 3)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.vertical, 2)
        } else {
            HStack(alignment: .top, spacing: 10) {
                Rectangle().fill(Theme.pink.opacity(0.7)).frame(width: 3)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(children.enumerated()), id: \.offset) { _, child in
                        BlockView(block: child, resolveImage: resolveImage)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 4)
            .padding(.leading, 2)
        }
    }

    private struct AlertInfo {
        let title: String
        let icon: String
        let color: Color
        let firstText: String
        let rest: [Markup]
    }

    private var alertInfo: AlertInfo? {
        guard let first = children.first as? Paragraph else { return nil }
        let text = first.plainText
        let map: [(String, String, String, Color)] = [
            ("[!NOTE]", "说明", "info.circle.fill", Theme.blueDark),
            ("[!TIP]", "提示", "lightbulb.fill", Theme.green),
            ("[!IMPORTANT]", "重要", "exclamationmark.bubble.fill", Theme.blueDark),
            ("[!WARNING]", "警告", "exclamationmark.triangle.fill", Theme.orange),
            ("[!CAUTION]", "小心", "xmark.octagon.fill", Theme.red)
        ]
        for (marker, title, icon, color) in map {
            if text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(marker) {
                var restText = text.replacingOccurrences(of: marker, with: "")
                restText = restText.trimmingCharacters(in: .whitespacesAndNewlines)
                let rest = Array(children.dropFirst())
                return AlertInfo(title: title, icon: icon, color: color, firstText: restText, rest: rest)
            }
        }
        return nil
    }
}

// MARK: - 表格

private struct MarkdownTableView: View {
    let table: Markdown.Table

    private var headerCells: [Markdown.Table.Cell] {
        Array(table.head.children).compactMap { $0 as? Markdown.Table.Cell }
    }

    private var rows: [[Markdown.Table.Cell]] {
        table.body.rows.map { row in
            Array(row.children).compactMap { $0 as? Markdown.Table.Cell }
        }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                if !headerCells.isEmpty {
                    GridRow {
                        ForEach(Array(headerCells.enumerated()), id: \.offset) { idx, cell in
                            cellView(cell, column: idx, header: true)
                        }
                    }
                    .background(Theme.fill)
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { rowIdx, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { idx, cell in
                            cellView(cell, column: idx, header: false)
                        }
                    }
                    .background(rowIdx % 2 == 0 ? Color.clear : Theme.surface.opacity(0.5))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Theme.separator, lineWidth: 1)
            )
            .padding(.vertical, 2)
        }
    }

    private func cellView(_ cell: Markdown.Table.Cell, column: Int, header: Bool) -> some View {
        Text(InlineRenderer.render(cell.children, size: 14, weight: header ? .semibold : .regular))
            .lineSpacing(3)
            .multilineTextAlignment(textAlign(column))
            .frame(minWidth: 84, maxWidth: 220, alignment: alignment(column))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .overlay(alignment: .trailing) {
                Rectangle().fill(Theme.separator).frame(width: 0.5)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.separator).frame(height: 0.5)
            }
    }

    private func alignment(_ column: Int) -> Alignment {
        guard column < table.columnAlignments.count,
              let a = table.columnAlignments[column] else { return .leading }
        switch a {
        case .center: return .center
        case .right: return .trailing
        case .left: return .leading
        }
    }

    private func textAlign(_ column: Int) -> SwiftUI.TextAlignment {
        guard column < table.columnAlignments.count,
              let a = table.columnAlignments[column] else { return .leading }
        switch a {
        case .center: return .center
        case .right: return .trailing
        case .left: return .leading
        }
    }
}

// MARK: - 行内渲染

private struct InlineStyle {
    var size: CGFloat
    var weight: Font.Weight = .regular
    var italic = false
    var strike = false
    var code = false
    var link: URL? = nil
    var color: Color = Theme.text

    var font: Font {
        if code {
            return .system(size: max(size - 2, 11), design: .monospaced)
        }
        var f = Font.system(size: size, weight: weight)
        if italic { f = f.italic() }
        return f
    }
}

private enum InlineRenderer {

    static func render(_ children: some Sequence<Markup>, size: CGFloat, weight: Font.Weight = .regular) -> AttributedString {
        var out = AttributedString()
        append(children, to: &out, style: InlineStyle(size: size, weight: weight))
        return out
    }

    static func renderPlain(_ text: String, size: CGFloat) -> AttributedString {
        var out = AttributedString()
        appendPlain(text, to: &out, style: InlineStyle(size: size))
        return out
    }

    private static func append(_ children: some Sequence<Markup>, to out: inout AttributedString, style: InlineStyle) {
        for child in children {
            if let text = child as? Markdown.Text {
                appendPlain(text.string, to: &out, style: style)
            } else if let code = child as? Markdown.InlineCode {
                var s = style
                s.code = true
                s.color = Theme.blueDark
                appendRun(code.code, to: &out, style: s)
            } else if let strong = child as? Strong {
                var s = style
                s.weight = .semibold
                append(strong.children, to: &out, style: s)
            } else if let emph = child as? Emphasis {
                var s = style
                s.italic = true
                append(emph.children, to: &out, style: s)
            } else if let strike = child as? Strikethrough {
                var s = style
                s.strike = true
                append(strike.children, to: &out, style: s)
            } else if let link = child as? Markdown.Link {
                var s = style
                s.link = link.destination.flatMap { URL(string: $0) }
                s.color = Theme.blueDark
                append(link.children, to: &out, style: s)
            } else if let image = child as? Markdown.Image {
                var s = style
                s.color = Theme.secondaryText
                appendRun("[图：\(image.title ?? image.source ?? "")]", to: &out, style: s)
            } else if child is SoftBreak {
                appendRun(" ", to: &out, style: style)
            } else if child is LineBreak {
                appendRun("\n", to: &out, style: style)
            } else if let html = child as? InlineHTML {
                appendRun(html.rawHTML, to: &out, style: style)
            } else if let inline = child as? InlineContainer {
                append(Array(inline.children), to: &out, style: style)
            } else if let plain = child as? PlainTextConvertibleMarkup {
                appendRun(plain.plainText, to: &out, style: style)
            }
        }
    }

    private static func appendRun(_ text: String, to out: inout AttributedString, style: InlineStyle) {
        guard !text.isEmpty else { return }
        let start = out.endIndex
        out.append(AttributedString(text))
        let range = start..<out.endIndex
        out[range].font = style.font
        out[range].foregroundColor = style.color
        if style.strike { out[range].strikethroughStyle = .single }
        if let link = style.link {
            out[range].link = link
            out[range].underlineStyle = .single
        }
    }

    /// 普通文字里识别行内公式：`\( … \)` 和 `$ … $`（要求中间像公式，避免把 “$5 和 $10” 当公式）
    private static func appendPlain(_ string: String, to out: inout AttributedString, style: InlineStyle) {
        if style.code {
            appendRun(string, to: &out, style: style)
            return
        }
        let chars = Array(string)
        var buffer = ""
        var i = 0

        func flush() {
            if !buffer.isEmpty {
                appendRun(buffer, to: &out, style: style)
                buffer = ""
            }
        }

        while i < chars.count {
            // \( ... \)
            if chars[i] == "\\", i + 1 < chars.count, chars[i + 1] == "(" {
                var j = i + 2
                var found = -1
                while j + 1 < chars.count {
                    if chars[j] == "\\", chars[j + 1] == ")" { found = j; break }
                    j += 1
                }
                if found > 0 {
                    flush()
                    let formula = String(chars[(i + 2)..<found])
                    appendRun(formula, to: &out, style: mathStyle(style))
                    i = found + 2
                    continue
                }
            }
            // $ ... $
            if chars[i] == "$" {
                var j = i + 1
                var found = -1
                while j < chars.count {
                    if chars[j] == "$" {
                        if j + 1 < chars.count, chars[j + 1] == "$" { j += 2; continue }
                        found = j
                        break
                    }
                    if chars[j] == "\n" { break }
                    j += 1
                }
                if found > i + 1 {
                    let inner = String(chars[(i + 1)..<found])
                    if isLikelyMath(inner) {
                        flush()
                        appendRun(inner, to: &out, style: mathStyle(style))
                        i = found + 1
                        continue
                    }
                }
            }
            buffer.append(chars[i])
            i += 1
        }
        flush()
    }

    private static func mathStyle(_ style: InlineStyle) -> InlineStyle {
        var s = style
        s.code = true
        s.color = Theme.blueDark
        return s
    }

    private static func isLikelyMath(_ s: String) -> Bool {
        if s.isEmpty || s.hasPrefix(" ") || s.hasSuffix(" ") { return false }
        let signals: [Character] = ["\\", "^", "_", "=", "+", "*", "/", "<", ">", "(", ")", "[", "]", "{", "}", "|"]
        if s.contains(where: { signals.contains($0) }) { return true }
        return s.unicodeScalars.contains { $0.value >= 0x0370 && $0.value <= 0x03FF }
    }
}