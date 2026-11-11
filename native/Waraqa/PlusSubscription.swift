import StoreKit
import SwiftUI

@MainActor
final class PlusSubscription: ObservableObject {
    static let productID = "com.alawyadnan.waraqa.plus.monthly"
    @Published private(set) var isActive = false
    @Published private(set) var hasLoaded = false
    private var refreshGeneration = 0

    @discardableResult
    func refresh() async -> Bool {
        refreshGeneration += 1
        let generation = refreshGeneration
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil, !transaction.isUpgraded {
                active = true
            }
        }
        guard !Task.isCancelled else { return false }
        if generation == refreshGeneration {
            isActive = active
            hasLoaded = true
        }
        return active
    }

    func watch() async {
        for await result in Transaction.updates {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID {
                await refresh()
                await transaction.finish()
            }
        }
    }
}

func plusText(_ english: String, _ arabic: String) -> String {
    AppLanguage.isArabic ? arabic : english
}

struct PlusPurchaseView: View {
    @EnvironmentObject private var subscription: PlusSubscription
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SubscriptionStoreView(productIDs: [PlusSubscription.productID]) {
            VStack(spacing: 12) {
                Image(systemName: "icloud").font(.largeTitle)
                    .foregroundStyle(Color.waraqaGreen)
                    .accessibilityHidden(true)
                Text("Thought Meadow Plus").font(.title2.bold())
                Text(plusText(
                    "Keep an optional iCloud notebook on your iPhones and invite people to edit shared checklists.",
                    "احتفظ بدفتر اختياري في iCloud على أجهزتك وادعُ الآخرين لتحرير القوائم المشتركة."
                ))
                Text(plusText(
                    "Apple shows the trial and renewal price before you confirm. A trial renews monthly unless canceled.",
                    "تعرض Apple التجربة وسعر التجديد قبل التأكيد. تتجدد التجربة شهريًا ما لم تلغِها."
                ))
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding()
        }
        .storeButton(.visible, for: .restorePurchases)
        .subscriptionStorePolicyDestination(
            url: URL(string: "https://alawyadnan.github.io/thought-meadow/privacy.html")!,
            for: .privacyPolicy
        )
        .subscriptionStorePolicyDestination(
            url: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!,
            for: .termsOfService
        )
        .onInAppPurchaseCompletion { _, result in
            if case .success(.success(.verified(let transaction))) = result,
               transaction.productID == PlusSubscription.productID {
                await subscription.refresh()
                await transaction.finish()
            }
        }
        .onChange(of: subscription.isActive) { _, active in
            if active { dismiss() }
        }
    }
}
