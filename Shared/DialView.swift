import SwiftUI

/// 24-hour dial: twelve colored segments of two hours each (split into their two single hours),
/// one animal each, a hand, the current animal in the middle, and a flag for the next routine.
/// In the last hour before the next routine the middle becomes a shrinking wedge, a full circle being one hour as in the timer.
/// The middle flips over to show the exact time in numbers. A sun marks noon at the top and a moon marks midnight at the bottom.
/// Laid out in a 400-unit design space (360 for the ring plus room for the sun and moon) and scaled to fit.
struct DialView: View {
    let moment: ZodiacMoment
    /// Minute of day and SF Symbol of the next routine, shown as a flag the hand travels toward.
    var nextMinutes: Int? = nil
    var nextSymbol: String? = nil
    /// Minutes left (0...60) to show as a wedge in the middle. Nil shows the current animal.
    var minutesLeft: Int? = nil
    /// Outline / hand color. Light on the dark sleep screen.
    var ink: Color = .ink
    /// Text color on top of `ink`.
    var onInk: Color = .white
    /// Show the exact time in the middle instead of the current animal.
    var showsTime: Bool = false

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let s = side / 400

            ZStack {
                // Outline behind the current segment.
                segment(centerDegrees: moment.current.dialDegrees, sweep: 31.3, color: ink, lineWidth: 70 * s, scale: s)

                // Each animal covers two hours: draw the two hours as separate halves, the later one a shade darker.
                ForEach(Zodiac.all) { z in
                    segment(centerDegrees: z.dialDegrees - 7.4, sweep: 14, color: z.color, lineWidth: 56 * s, scale: s)
                    segment(centerDegrees: z.dialDegrees + 7.4, sweep: 14, color: z.color, lineWidth: 56 * s, scale: s)
                    segment(centerDegrees: z.dialDegrees + 7.4, sweep: 14, color: Color.black.opacity(0.12), lineWidth: 56 * s, scale: s)
                }

                ForEach(Zodiac.all) { z in
                    let radians = z.dialDegrees * Double.pi / 180
                    Image(z.imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40 * s, height: 40 * s)
                        .offset(x: CGFloat(cos(radians)) * 150 * s, y: CGFloat(sin(radians)) * 150 * s)
                }

                // Noon and midnight markers, just outside the ring.
                skyBadge(symbol: "sun.max.fill", tint: Color(hex: 0xF29D1D), fill: Color(hex: 0xFFF6D6), active: moment.isDaytime, scale: s)
                    .offset(y: -186 * s)
                skyBadge(symbol: "moon.stars.fill", tint: Color(hex: 0xFFE27A), fill: Color(hex: 0x1C2147), active: !moment.isDaytime, scale: s)
                    .offset(y: 186 * s)

                // Hand
                ZStack {
                    Capsule()
                        .fill(ink)
                        .frame(width: 5 * s, height: 104 * s)
                        .offset(y: -52 * s)
                    Triangle()
                        .fill(ink)
                        .frame(width: 18 * s, height: 18 * s)
                        .offset(y: -109 * s)
                }
                .rotationEffect(.degrees(moment.handDegrees))

                // Next routine flag
                if let nextMinutes, let nextSymbol {
                    let radians = (Double(nextMinutes - 720) / 4 - 90) * Double.pi / 180
                    Image(systemName: nextSymbol)
                        .font(.system(size: 15 * s, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 30 * s, height: 30 * s)
                        .background(Color.white, in: Circle())
                        .overlay(Circle().stroke(Color.ink, lineWidth: 2.5 * s))
                        .offset(x: CGFloat(cos(radians)) * 98 * s, y: CGFloat(sin(radians)) * 98 * s)
                }

                // Center: the current animal or the wedge of time left, or the exact time on its back.
                ZStack {
                    ZStack {
                        if let minutesLeft {
                            Circle()
                                .fill(Color.white)
                            Wedge(fraction: Double(minutesLeft) / 60)
                                .fill(Color.timerWedge)
                                .animation(.linear(duration: 1), value: minutesLeft)
                        } else {
                            Circle()
                                .fill(moment.current.color)
                            Image(moment.current.imageName)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 116 * s, height: 116 * s)
                        }
                    }
                    .modifier(FlipFace(angle: showsTime ? 180 : 0, isBack: false))

                    ZStack {
                        Circle()
                            .fill(ink)
                        VStack(spacing: 0) {
                            Text(moment.meridiem)
                                .font(.system(size: max(17, 20 * s), weight: .bold))
                                .opacity(0.8)
                            Text(moment.hourMinuteText)
                                .font(.system(size: max(17, 46 * s), weight: .heavy, design: .rounded))
                                .monospacedDigit()
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(onInk)
                        .padding(.horizontal, 14 * s)
                    }
                    .modifier(FlipFace(angle: showsTime ? 180 : 0, isBack: true))
                }
                .frame(width: 148 * s, height: 148 * s)
                .overlay(Circle().stroke(ink, lineWidth: 5 * s))
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// Sun or moon in a small circle. The one that is in the sky right now is drawn larger.
    private func skyBadge(symbol: String, tint: Color, fill: Color, active: Bool, scale s: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 16 * s, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 28 * s, height: 28 * s)
            .background(fill, in: Circle())
            .overlay(Circle().stroke(ink, lineWidth: 2.5 * s))
            .scaleEffect(active ? 1 : 0.8)
            .animation(.easeInOut(duration: 0.6), value: active)
    }

    /// An arc of `sweep` degrees centered on `centerDegrees`, on a circle of radius 150 design units.
    private func segment(centerDegrees: Double, sweep: Double, color: Color, lineWidth: CGFloat, scale s: CGFloat) -> some View {
        Circle()
            .trim(from: 0, to: CGFloat(sweep / 360))
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
            .frame(width: 300 * s, height: 300 * s)
            .rotationEffect(.degrees(centerDegrees - sweep / 2))
    }
}

/// Rotates a face around the Y axis and hides it while it faces away.
struct FlipFace: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let visible = isBack ? angle > 90 : angle <= 90
        content
            .opacity(visible ? 1 : 0)
            .rotation3DEffect(
                .degrees(isBack ? angle - 180 : angle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.4
            )
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct Wedge: Shape {
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let amount = min(max(fraction, 0), 1)
        guard amount > 0 else { return path }
        if amount >= 1 {
            path.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            return path
        }
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * amount), clockwise: false)
        path.closeSubpath()
        return path
    }
}

extension Color {
    static let timerWedge = Color(hex: 0xD1553F)
}

#Preview {
    DialView(moment: ZodiacMoment(date: .now), nextMinutes: 18 * 60, nextSymbol: "fork.knife")
        .padding()
        .background(Color.ground)
}
