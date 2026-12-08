import SwiftUI

struct EggPicker: View {
    let scale: CGFloat
    let choose: (Nature) -> Void
    @ViewState private var hovered: Nature?

    var body: some View {
        HStack(spacing: 9 * scale) {
            ForEach(Nature.allCases, id: \.self) { nature in
                EggChoice(nature: nature, scale: scale, hovered: hovered == nature) {
                    choose(nature)
                }
                .onHover { inside in
                    if inside { hovered = nature }
                    else if hovered == nature { hovered = nil }
                }
            }
        }
        .foregroundStyle(Color.journalInk)
    }

}

private struct EggChoice: View {
    let nature: Nature
    let scale: CGFloat
    let hovered: Bool
    let choose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let animateHop = hovered && !reduceMotion
        return Button(action: choose) {
            VStack(spacing: 0) {
                ZStack {
                    if hovered {
                        VStack(spacing: -scale) {
                            Text(nature.face)
                                .font(.system(size: 12 * scale, weight: .medium))
                                .padding(.horizontal, 9 * scale).padding(.vertical, 2 * scale)
                                .background(.white, in: Capsule())
                            BubbleTip().fill(.white).frame(width: 8 * scale, height: 4 * scale)
                        }
                        .shadow(color: .brown.opacity(0.18), radius: scale, y: scale)
                        .transition(reduceMotion ? .opacity : .offset(y: 3 * scale).combined(with: .opacity))
                    }
                }
                .frame(height: 30 * scale)
                .animation(.easeOut(duration: 0.12), value: hovered)
                ZStack(alignment: .bottom) {
                    LilyPad().fill(Color.sage.opacity(hovered ? 0.32 : 0.17))
                        .frame(width: 73 * scale, height: 10 * scale)
                    if let egg = CharacterPack.pictures["egg"] {
                        Image(decorative: egg, scale: 1).resizable().interpolation(.high).scaledToFit()
                            .frame(height: 59 * scale)
                            .padding(.bottom, 4 * scale)
                            .keyframeAnimator(initialValue: CGFloat.zero, trigger: hovered) { image, lift in
                                image.offset(y: animateHop ? -lift * scale : 0)
                            } keyframes: { _ in
                                CubicKeyframe(6, duration: 0.13)
                                CubicKeyframe(0, duration: 0.19)
                            }
                    }
                }
                .padding(.bottom, 5 * scale)
                Text(nature.rawValue)
                    .font(.system(size: 10.5 * scale, weight: .semibold))
                    .padding(.horizontal, 8 * scale).padding(.vertical, 2 * scale)
                    .background(hovered ? Color.sage.opacity(0.17) : .clear, in: Capsule())
            }
            .frame(width: 104 * scale)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("选择" + nature.rawValue + "性格")
        .accessibilityHint(nature.face)
    }
}

private struct BubbleTip: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

private struct LilyPad: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0.64, y: 0.57))
        p.addLine(to: CGPoint(x: 0.91, y: 0.73))
        p.addQuadCurve(to: CGPoint(x: 0.48, y: 1), control: CGPoint(x: 0.83, y: 1))
        p.addQuadCurve(to: CGPoint(x: 0, y: 0.49), control: CGPoint(x: 0, y: 0.99))
        p.addQuadCurve(to: CGPoint(x: 0.52, y: 0), control: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: 1, y: 0.52), control: CGPoint(x: 0.99, y: 0))
        p.closeSubpath()
        return p.applying(CGAffineTransform(scaleX: rect.width, y: rect.height))
    }
}
