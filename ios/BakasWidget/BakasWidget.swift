import SwiftUI
import WidgetKit

/// The home-screen widget: the last weeks of the grid and the streak, plus
/// what is done today on the medium size. Everything it shows is worked out
/// in Dart, a month ahead (`home_widget_days.dart`); this only draws it.
@main
struct BakasWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BakasWidget", provider: Days()) { entry in
      BakasWidgetView(entry: entry)
        .containerBackground(Color("WidgetBackground"), for: .widget)
        .widgetURL(URL(string: "bakas://today?homeWidget"))
    }
    .configurationDisplayName("widget_name")
    .description("widget_description")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

/// What Bakas saved for the widget (`homeWidgetJson`).
struct Shown: Decodable {
  struct Day: Decodable {
    let date: String
    let grid: String
    let streak: String
    let streakLabel: String
    let done: String?
  }

  let message: String?
  let days: [Day]

  static func read() -> Shown? {
    guard
      let json = UserDefaults(suiteName: "group.com.blacksaint.bakas")?.string(forKey: "grid")
    else { return nil }
    return try? JSONDecoder().decode(Shown.self, from: Data(json.utf8))
  }
}

struct Entry: TimelineEntry {
  let date: Date
  let day: Shown.Day?
  let message: String?

  static let empty = Entry(date: .now, day: nil, message: nil)
}

/// One entry per day, each from its midnight.
struct Days: TimelineProvider {
  func placeholder(in context: Context) -> Entry { .empty }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(entries().first ?? .empty)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    completion(Timeline(entries: entries(), policy: .atEnd))
  }

  private func entries() -> [Entry] {
    guard let shown = Shown.read() else { return [.empty] }
    let format = DateFormatter()
    format.calendar = Calendar(identifier: .gregorian)
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyy-MM-dd"
    let today = format.string(from: .now)
    var entries = shown.days.filter { $0.date >= today }.compactMap { day in
      format.date(from: day.date).map { Entry(date: $0, day: day, message: shown.message) }
    }
    // Bakas hasn't been opened for longer than it worked out, or nobody is
    // signed in. After the last day it's the same.
    if entries.isEmpty {
      return [Entry(date: .now, day: nil, message: shown.message)]
    }
    if let last = entries.last,
      let after = Calendar.current.date(byAdding: .day, value: 1, to: last.date)
    {
      entries.append(Entry(date: after, day: nil, message: shown.message))
    }
    return entries
  }
}

struct BakasWidgetView: View {
  @Environment(\.widgetFamily) private var family

  let entry: Entry

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      GridSquares(grid: entry.day?.grid)
        .accessibilityHidden(true)
      if let day = entry.day, entry.message == nil {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(verbatim: day.streak)
            .font(.custom("SpaceMono-Bold", size: 20, relativeTo: .title3))
            .foregroundStyle(Color("WidgetInk"))
          Text(verbatim: day.streakLabel)
          if family == .systemMedium, let done = day.done {
            Spacer(minLength: 0)
            Text(verbatim: done)
          }
        }
        .font(.custom("Inter", size: 12, relativeTo: .caption))
        .foregroundStyle(Color("WidgetInkBody"))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
      } else {
        Group {
          if let message = entry.message {
            Text(verbatim: message)
          } else {
            Text("widget_empty")
          }
        }
        .font(.custom("InstrumentSerif-Regular", size: 18, relativeTo: .title3))
        .foregroundStyle(Color("WidgetInk"))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      }
    }
    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
  }
}

/// As many of the last weeks as fit, today outlined. Without a grid (signed
/// out, or Bakas never opened) every square is empty.
struct GridSquares: View {
  let grid: String?

  private static let rows = 7
  /// A square's share of its column's width; the rest is the gap (12 + 3 in
  /// the app).
  private static let square = 0.8
  /// Around today, just outside its square.
  private static let outline = 1.5

  var body: some View {
    Canvas { context, size in
      let outline = Self.outline
      let squares = Array(grid ?? String(repeating: "0", count: 26 * Self.rows))
      let stride = (size.height - 2 * outline) / (Double(Self.rows - 1) + Self.square)
      let cell = stride * Self.square
      let weeks = (squares.count + Self.rows - 1) / Self.rows
      let columns = min(weeks, Int((size.width - 2 * outline - cell) / stride) + 1)
      guard columns > 0 else { return }
      // Whatever is left over goes between the columns, edge to edge.
      let across =
        columns > 1 ? (size.width - 2 * outline - cell) / Double(columns - 1) : stride

      for index in max(0, (weeks - columns) * Self.rows)..<squares.count {
        let rect = CGRect(
          x: outline + Double(index / Self.rows - (weeks - columns)) * across,
          y: outline + Double(index % Self.rows) * stride,
          width: cell,
          height: cell)
        let radius = cell * 0.25
        context.fill(
          Path(roundedRect: rect, cornerRadius: radius),
          with: .color(Self.color(squares[index])))
        if grid != nil, index == squares.count - 1 {
          context.stroke(
            Path(
              roundedRect: rect.insetBy(dx: -outline / 2, dy: -outline / 2),
              cornerRadius: radius),
            with: .color(Color("WidgetInk")), lineWidth: outline)
        } else if squares[index] == "f" {
          context.stroke(
            Path(
              roundedRect: rect.insetBy(dx: outline / 2, dy: outline / 2),
              cornerRadius: radius),
            with: .color(Color("WidgetIceInk")), lineWidth: outline)
        }
      }
    }
  }

  private static func color(_ square: Character) -> Color {
    switch square {
    case "1": Color("WidgetGlow1")
    case "2": Color("WidgetGlow2")
    case "3": Color("WidgetGlow3")
    case "4": Color("WidgetGlow4")
    case "f": Color("WidgetIce")
    default: Color("WidgetEmptySquare")
    }
  }
}
