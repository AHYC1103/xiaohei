import SwiftUI
import Markdown

// SwiftUI.Text 与 Markdown.Text 同名，这里统一指 SwiftUI 的
private typealias Text = SwiftUI.Text

/// 把 Markdown 的块画出来。一个块一个 View，不做通用排版引擎。
struct BlockView: View {
    let block: Markup
    let resolveImage: (String) -> URL?

    var body: some View {
        switch block {
        case let h as Heading:
            Text(inline: h.children)
                .font(.system(size: h.level <= 2 ? 21 : 18, weight: .semibold))
                .padding(.top, h.level <= 2 ? 18 : 12)
                .frame(maxWidth: .infinity, alignment: .leading)

        case let p as Paragraph:
            if let image = singleImage(in: p) {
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
                .padding(.vertical, 10)
            } else {
                Text(inline: p.children)
                    .font(.system(size: 16))
                    .lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

        case let list as UnorderedList:
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(list.listItems.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("·").font(.system(size: 16, weight: .bold))
                        Text(inline: item.children.flatMap { $0.children })
                            .font(.system(size: 16))
                            .lineSpacing(4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 4)

        case let list as OrderedList:
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(list.listItems.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(Int(list.startIndex) + idx).")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.secondaryText)
                        Text(inline: item.children.flatMap { $0.children })
                            .font(.system(size: 16))
                            .lineSpacing(4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 4)

        case let code as CodeBlock:
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code.code)
                    .font(.system(size: 13, design: .monospaced))
                    .padding(14)
            }
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.vertical, 8)

        case let quote as BlockQuote:
            HStack(alignment: .top, spacing: 10) {
                Rectangle().fill(Theme.secondaryText.opacity(0.4)).frame(width: 2)
                Text(inline: Array(quote.children.flatMap { ($0 as? Paragraph).map { Array($0.children) } ?? [] }))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.secondaryText)
                    .lineSpacing(4)
            }
            .padding(.vertical, 6)

        case is ThematicBreak:
            Rectangle().fill(Theme.separator).frame(height: 1).padding(.vertical, 14)

        default:
            EmptyView()
        }
    }

    private func emptyImageNote(_ alt: String) -> some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Theme.surface)
            .frame(height: 120)
            .overlay(Text(alt.isEmpty ? "图片未加载" : alt)
                .font(.footnote).foregroundStyle(Theme.secondaryText))
    }

    private func singleImage(in p: Paragraph) -> Markdown.Image? {
        let kids = Array(p.children)
        guard kids.count == 1, let img = kids[0] as? Markdown.Image else { return nil }
        return img
    }
}

// MARK: - 行内样式

private extension Text {
    /// 只处理三种行内：`code`、**粗体**、链接文字（链接暂不加点击）。
    init(inline children: some Sequence<Markup>) {
        var out = Text("")
        for child in children {
            if let code = child as? Markdown.InlineCode {
                out = out + Text(code.code)
                    .font(.system(size: 14, design: .monospaced))
            } else if let strong = child as? Strong {
                out = out + Text(String(strong.plainText)).bold()
            } else if let link = child as? Markdown.Link {
                out = out + Text(link.plainText).underline()
            } else if let text = child as? Markdown.Text {
                out = out + Text(text.string)
            } else {
                out = out + Text((child as? InlineMarkup)?.plainText ?? "")
            }
        }
        self = out
    }
}
