import HealthKit
import SwiftUI

@main
struct RowerApp: App {
    var body: some Scene {
        WindowGroup { HealthTestView() }
    }
}

struct HealthTestView: View {
    @State private var status = "Not tested yet"
    private let store = HKHealthStore()

    var body: some View {
        VStack(spacing: 24) {
            Button("Connect Apple Health") { Task { await connect() } }
                .buttonStyle(.borderedProminent)
            Text(status)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
        }
        .padding()
    }

    private func connect() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            status = "Health data is not available on this device"
            return
        }
        do {
            try await store.requestAuthorization(
                toShare: [HKObjectType.workoutType()],
                read: [HKObjectType.workoutType()])
            let allowed = store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
            status = allowed ? "HealthKit works: workout writing allowed" : "Request done, but writing is not allowed"
        } catch {
            status = "Error: \(error.localizedDescription)"
        }
    }
}
