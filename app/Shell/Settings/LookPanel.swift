import OpenspotCore
import SwiftUI

struct LookPanel: View {
    let swatch: Theme.Appearance
    let glass: Theme.Glass
    let layout: Theme.Layout
    let spots: [LookSpot]
    @Environment(\.spotDrawsGlass) private var drawsGlass

    private var faces: SpotType.Faces { SpotType.Faces(layout.type) }
    private var padding: CGFloat { CGFloat(layout.space.padding) }
    private var rowGap: CGFloat { CGFloat(layout.space.rowGap) }

    private var isOneCard: Bool { spots.count == 1 }

    private var ink: AnyShapeStyle {
        glass.takesInk || !drawsGlass ? AnyShapeStyle(swatch.ink.color) : AnyShapeStyle(HierarchicalShapeStyle.primary)
    }

    private var secondaryInk: AnyShapeStyle {
        glass.takesInk || !drawsGlass ? AnyShapeStyle(swatch.ink.color.opacity(swatch.secondary)) : AnyShapeStyle(HierarchicalShapeStyle.secondary)
    }

    var size: CGSize {
        if isOneCard { return CGSize(width: layout.width(columns: SpotSize.wide.columns), height: layout.height(rows: SpotSize.wide.rows)) }
        let width = layout.width(columns: SpotTokens.columns)
        let height = layout.fieldHeight + (rowGap + layout.height(rows: 1)) * 3
        return CGSize(width: width, height: height)
    }

    var body: some View {
        let faces = faces
        if isOneCard {
            card(at: 0, size: .wide, faces: faces)
        } else {
            panel(faces)
        }
    }

    private func panel(_ faces: SpotType.Faces) -> some View {
        VStack(alignment: .leading, spacing: rowGap) {
            field(faces)
            HStack(spacing: CGFloat(layout.space.columnGap)) {
                ForEach(0..<2, id: \.self) { card(at: $0, size: .wide, faces: faces) }
            }
            HStack(spacing: CGFloat(layout.space.columnGap)) {
                ForEach(2..<6, id: \.self) { card(at: $0, size: .small, faces: faces) }
            }
            HStack(spacing: CGFloat(layout.space.columnGap)) {
                ForEach(6..<10, id: \.self) { card(at: $0, size: .small, faces: faces) }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    @ViewBuilder
    private func glass(_ shape: SpotRoundShape) -> some View {
        if drawsGlass {
            Color.clear.spotGlass(SpotTheme.glass(glass).tint(swatch.glassTint.color), in: shape)
        } else {
            shape.fill(swatch.glass.color).overlay(shape.stroke(SpotTheme.pictureRim, lineWidth: SpotTokens.pictureRimLine))
        }
    }

    private func field(_ faces: SpotType.Faces) -> some View {
        let shape = SpotRoundShape(radius: layout.corner(for: .strip))
        return HStack(spacing: SpotTokens.fieldTextGap) {
            Image(systemName: "magnifyingglass")
            Text("Search")
        }
        .font(faces.input)
        .foregroundStyle(secondaryInk)
        .padding(.horizontal, padding)
        .frame(width: layout.width(columns: SpotTokens.columns), height: layout.fieldHeight, alignment: .leading)
        .background(glass(shape))
    }

    private func card(at index: Int, size: SpotSize, faces: SpotType.Faces) -> some View {
        let spot = spots.isEmpty ? nil : spots[index % spots.count]
        let shape = SpotRoundShape(radius: layout.corner(for: size))
        let isActive = !isOneCard && index == SpotTokens.settingsLookActive
        return HStack(spacing: layout.wordsGap) {
            Image(systemName: spot?.symbol ?? "square")
                .font(SpotType.glyph)
                .foregroundStyle(isActive ? AnyShapeStyle(swatch.glyphOnSolid.color) : index == 0 ? AnyShapeStyle(swatch.accent.color) : ink)
                .frame(width: CGFloat(layout.space.glyph), height: CGFloat(layout.space.glyph))
            if size.columns > 1, let name = spot?.name, !name.isEmpty {
                Text(name)
                    .font(faces.title)
                    .foregroundStyle(ink)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, size.columns > 1 ? padding : 0)
        .frame(width: layout.width(columns: size.columns), height: layout.height(rows: size.rows), alignment: size.columns > 1 ? .leading : .center)
        .background(isActive ? swatch.solid.color : swatch.ink.color.opacity(swatch.fill), in: shape)
        .background { if !isActive { glass(shape) } }
    }
}
