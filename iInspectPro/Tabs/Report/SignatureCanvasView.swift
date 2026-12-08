import SwiftUI

struct SignatureCanvasView: View {
    @Binding var strokes: [[CGPoint]]
    @State private var currentStroke: [CGPoint] = []

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white)

                Path { path in
                    for stroke in strokes {
                        addStroke(stroke, to: &path)
                    }
                    addStroke(currentStroke, to: &path)
                }
                .stroke(Color.black, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        currentStroke.append(value.location)
                    }
                    .onEnded { _ in
                        if !currentStroke.isEmpty {
                            strokes.append(currentStroke)
                            currentStroke = []
                        }
                    }
            )
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func addStroke(_ stroke: [CGPoint], to path: inout Path) {
        guard let first = stroke.first else { return }
        path.move(to: first)
        for pt in stroke.dropFirst() {
            path.addLine(to: pt)
        }
    }

    @MainActor
    static func renderImage(strokes: [[CGPoint]], size: CGSize) -> UIImage? {
        guard !strokes.isEmpty else { return nil }
        let view = ZStack {
            Color.white
            Path { path in
                for stroke in strokes {
                    guard let first = stroke.first else { continue }
                    path.move(to: first)
                    for pt in stroke.dropFirst() {
                        path.addLine(to: pt)
                    }
                }
            }
            .stroke(Color.black, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size.width, height: size.height)
        .environment(\.layoutDirection, .leftToRight)

        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        return renderer.uiImage
    }
}
