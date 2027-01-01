import SwiftUI
import UIKit

/// The website and the offline policy share the same bundled text.
private struct RibbonPrivacy: Decodable {
    struct Paragraph: Decodable {
        let title: String
        let body: String
    }

    let version: String
    let supportEmail: String
    let supportNote: String
    let sections: [Paragraph]

    static let current: RibbonPrivacy? = {
        guard let url = Bundle.main.url(forResource: "RibbonPrivacy", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(RibbonPrivacy.self, from: data)
    }()
}

struct PrivacySettings: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let analytics = UsageAnalytics.shared

    var body: some View {
        Section {
            NavigationLink {
                PrivacyPolicyView()
            } label: {
                Label("Privacy Policy", systemImage: "hand.raised")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("settings.privacy")
            NavigationLink {
                SupportView()
            } label: {
                if typeSize.ribbonStacked {
                    Text("Contact Support").font(.body).fixedSize(horizontal: false, vertical: true)
                } else {
                    Label("Contact Support", systemImage: "questionmark.circle")
                }
            }
            .accessibilityIdentifier("settings.support")
            Toggle(isOn: Binding(
                get: { analytics.isEnabled },
                set: { analytics.setEnabled($0) }
            )) {
                Text("Share usage data").font(.body).fixedSize(horizontal: false, vertical: true)
            }
            .tint(Color.ribbonSage)
            .accessibilityIdentifier("settings.analytics")
            Toggle(isOn: Binding(
                get: { analytics.sharesCrashes },
                set: { analytics.setCrashSharing($0) }
            )) {
                Text("Share crash reports").font(.body).fixedSize(horizontal: false, vertical: true)
            }
            .tint(Color.ribbonSage)
            .accessibilityIdentifier("settings.crashes")
        } header: {
            Text("Privacy & Support").foregroundStyle(Color.ribbonMuted)
        } footer: {
            Text("Choose one or leave both off. Turning one on turns the other off to keep usage history out of crash reports. Firebase Analytics uses general activity, an app identifier and approximate region. Crashlytics shares technical crash and device details starting next launch.")
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(Color.ribbonMuted)
        }
    }
}

private struct PrivacyPolicyView: View {
    var body: some View {
        List {
            if let policy = RibbonPrivacy.current {
                Section {
                    ForEach(policy.sections, id: \.title) { paragraph in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(paragraph.title)
                                .font(.ribbonSerif(19, weight: .semibold))
                                .accessibilityAddTraits(.isHeader)
                            Text(paragraph.body)
                                .font(.body)
                                .textSelection(.enabled)
                        }
                        .foregroundStyle(Color.ribbonInk)
                        .padding(.vertical, 6)
                    }
                } header: {
                    Text(policy.version)
                }
            } else {
                Text("The policy could not be loaded. Please contact support.")
            }
            NavigationLink("Contact Support") { SupportView() }
        }
        .scrollContentBackground(.hidden)
        .background(Color.ribbonCream)
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SupportView: View {
    @Environment(\.openURL) private var openURL
    @State private var mailUnavailable = false
    @State private var copied = false

    var body: some View {
        List {
            if let policy = RibbonPrivacy.current {
                Section {
                    Text(policy.supportNote)
                        .foregroundStyle(Color.ribbonInk)
                    Button {
                        guard let url = URL(string: "mailto:\(policy.supportEmail)") else {
                            mailUnavailable = true
                            return
                        }
                        openURL(url) { accepted in
                            mailUnavailable = !accepted
                        }
                    } label: {
                        Label("Email support", systemImage: "envelope")
                    }
                    .accessibilityIdentifier("support.email")
                    Button {
                        UIPasteboard.general.string = policy.supportEmail
                        copied = true
                    } label: {
                        HStack {
                            Text(verbatim: policy.supportEmail)
                                .foregroundStyle(Color.ribbonInk)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        }
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                    }
                    .accessibilityLabel("Copy email address")
                    .accessibilityValue(copied ? "Copied" : policy.supportEmail)
                    .accessibilityIdentifier("support.copy")
                } header: {
                    Text("Contact the Ribbon team")
                } footer: {
                    if copied {
                        Text("Email address copied.")
                    } else if mailUnavailable {
                        Text("No email app opened. Tap the address to copy it.")
                    } else {
                        Text("Tap the address to copy it. You choose what to send.")
                    }
                }
            }
            Section("Listening help") {
                Text("For offline listening, open Bible → Downloads. To save the current chapter, open More → Audio queue in the player and tap the download icon.")
                Text("If playback stops, check your connection or try a downloaded chapter. Tell us whether the problem happens online or offline.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.ribbonCream)
        .navigationTitle("Contact Support")
        .navigationBarTitleDisplayMode(.inline)
    }
}
