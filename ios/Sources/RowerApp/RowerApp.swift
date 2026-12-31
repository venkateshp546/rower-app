import SwiftUI

@main
struct RowerApp: App {
    @StateObject private var model = RowModel()

    var body: some Scene {
        WindowGroup {
            TabView {
                RowView(model: model, bluetooth: model.bluetooth)
                    .tabItem { Label("Row", systemImage: "figure.rower") }
                HistoryView(model: model)
                    .tabItem { Label("History", systemImage: "list.bullet") }
            }
        }
    }
}

struct Tile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct RowView: View {
    @ObservedObject var model: RowModel
    @ObservedObject var bluetooth: RowerBluetooth

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(bluetooth.status).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Tile(title: "Time", value: clock(model.startedAt.map { Int(context.date.timeIntervalSince($0)) } ?? 0))
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    Tile(title: "Meters", value: "\(model.meters)")
                    Tile(title: "Pace /500m", value: model.pace.map(clock) ?? "–")
                    Tile(title: "Strokes/min", value: model.rate.map { String(format: "%.0f", $0) } ?? "–")
                    Tile(title: "Strokes", value: "\(model.strokes)")
                    Tile(title: "Watts", value: model.power.map { "\($0)" } ?? "–")
                    Tile(title: "Calories", value: "\(model.kcal)")
                    Tile(title: "Resistance", value: model.resistance.map { "\($0)" } ?? "–")
                }
                Button("Finish and save") { model.finish() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(model.startedAt == nil)
                Text(model.message).font(.footnote).multilineTextAlignment(.center)
            }
            .padding()
        }
    }
}

struct HistoryView: View {
    @ObservedObject var model: RowModel

    var body: some View {
        NavigationStack {
            List(model.history) { w in
                VStack(alignment: .leading, spacing: 4) {
                    Text(w.start, format: .dateTime.month().day().hour().minute()).font(.headline)
                    Text("\(w.meters) m · \(clock(w.seconds)) · \(w.strokes) strokes · \(w.kcal) kcal")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .overlay { if model.history.isEmpty { Text("No saved workouts yet").foregroundStyle(.secondary) } }
            .navigationTitle("History")
        }
    }
}
