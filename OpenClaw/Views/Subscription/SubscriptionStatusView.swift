import SwiftUI
import StoreKit

struct SubscriptionStatusView: View {
    @Environment(SubscriptionManager.self) private var subscriptionManager
    @Environment(\.dismiss) private var dismiss

    @State private var showPaywall: Bool = false

    var body: some View {
        List {
            // Current Plan Section
            Section {
                currentPlanRow
            } header: {
                Text("Current Plan")
            }

            // Pro Features Section (if subscribed)
            if subscriptionManager.hasProAccess {
                Section {
                    featureRow("Session Management", icon: "list.bullet.rectangle.portrait")
                    featureRow("Cron Job Scheduling", icon: "clock.arrow.circlepath")
                    featureRow("Gateway Configuration", icon: "gearshape.2")
                    featureRow("Advanced Settings", icon: "slider.horizontal.3")
                } header: {
                    Text("Pro Features")
                } footer: {
                    Text("All pro features are unlocked with your subscription.")
                }
            }

            // Actions Section
            Section {
                if subscriptionManager.hasProAccess {
                    Button {
                        Task {
                            await subscriptionManager.showManageSubscriptions()
                        }
                    } label: {
                        Label("Manage Subscription", systemImage: "creditcard")
                    }
                } else {
                    Button {
                        showPaywall = true
                    } label: {
                        Label("Upgrade to Pro", systemImage: "crown.fill")
                            .foregroundStyle(.blue)
                    }

                    Button {
                        Task {
                            await subscriptionManager.restorePurchases()
                        }
                    } label: {
                        if subscriptionManager.isLoading {
                            HStack {
                                ProgressView().scaleEffect(0.8)
                                Text("Restoring...")
                            }
                        } else {
                            Label("Restore Purchases", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(subscriptionManager.isLoading)
                }
            } header: {
                Text("Actions")
            }

            // Error display
            if let error = subscriptionManager.error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
        }
        .navigationTitle("Subscription")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
        .refreshable {
            await subscriptionManager.checkEntitlements()
        }
    }

    // MARK: - Current Plan Row

    private var currentPlanRow: some View {
        HStack(spacing: 16) {
            // Plan icon
            ZStack {
                Circle()
                    .fill(planColor.opacity(0.2))
                    .frame(width: 48, height: 48)

                Image(systemName: planIcon)
                    .font(.title2)
                    .foregroundStyle(planColor)
            }

            // Plan details
            VStack(alignment: .leading, spacing: 4) {
                Text(subscriptionManager.currentPlan.displayName)
                    .font(.headline)

                Text(planDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Status badge
            if subscriptionManager.hasProAccess {
                Text("Active")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.green)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Feature Row

    private func featureRow(_ title: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(.blue)
                .frame(width: 24)

            Text(title)
                .font(.body)

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        }
    }

    // MARK: - Computed Properties

    private var planColor: Color {
        subscriptionManager.hasProAccess ? .yellow : .secondary
    }

    private var planIcon: String {
        subscriptionManager.hasProAccess ? "crown.fill" : "person.fill"
    }

    private var planDescription: String {
        switch subscriptionManager.currentPlan {
        case .free:
            return "Basic features only"
        case .monthly:
            return "Billed monthly"
        case .yearly:
            return "Billed annually"
        }
    }
}

#Preview {
    NavigationStack {
        SubscriptionStatusView()
    }
    .environment(SubscriptionManager())
}
