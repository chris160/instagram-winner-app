import SwiftUI

/// A winner shown as a raffle ticket: a numbered stub and the person's name.
struct Ticket<Content: View>: View {
    let number: Int
    let isTest: Bool
    @ViewBuilder let content: Content

    private static var stubWidth: CGFloat { 72 }

    var body: some View {
        HStack(spacing: 0) {
            Text("\(number)")
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .foregroundStyle(isTest ? .white : Color(red: 0.97, green: 0.79, blue: 0.28))
                .minimumScaleFactor(0.5)
                .frame(width: Self.stubWidth)
                .frame(maxHeight: .infinity)
                .background(isTest ? Color(red: 0.70, green: 0.15, blue: 0.12)
                                   : Color(red: 0.04, green: 0.43, blue: 0.31))
                .accessibilityHidden(true)
            content
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 96)
        .background(Color("Card"))
        .clipShape(TicketShape(notchX: Self.stubWidth))
    }
}

/// A rounded rectangle with a notch at the top and bottom, where the stub tears off.
struct TicketShape: Shape {
    let notchX: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 8
        var notches = Path()
        for y in [rect.minY, rect.maxY] {
            notches.addEllipse(in: CGRect(
                x: rect.minX + notchX - radius, y: y - radius,
                width: radius * 2, height: radius * 2
            ))
        }
        return Path(roundedRect: rect, cornerRadius: 16).subtracting(notches)
    }
}
