import SwiftUI

/// One prayer time as a view needs it.
struct PrayerSlot: Identifiable {
    let prayer: Prayer
    let time: String
    /// Set only for the period that is running now.
    let active: ActivePrayerState?
    let hasPassed: Bool

    var id: Prayer { prayer }
    var isActive: Bool { active != nil }

    func countdown(_ locale: Locale) -> String? {
        active?.remaining.countdownText(locale: locale)
    }
}

/// Progress through the current period.
struct PeriodProgress: View {
    let value: Double?
    var tint: Color

    var body: some View {
        if let value {
            ProgressView(value: value)
                .progressViewStyle(.linear)
                .controlSize(.small)
                .tint(tint)
                .accessibilityHidden(true)
        }
    }
}

/// Current period with its countdown, shown above the plain styles.
struct CurrentPeriodView: View {
    let state: ActivePrayerState
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: state.prayer.systemImage)
                    .font(.title)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(state.prayer.tint)
                    .frame(width: 34)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.prayer.localizedName)
                        .font(.headline)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(state.remaining.countdownText(locale: locale))
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text(L10n.text("label.remaining"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            PeriodProgress(value: state.progress, tint: state.prayer.tint)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: List

struct PrayerListRow: View {
    let slot: PrayerSlot

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: slot.prayer.systemImage)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(slot.hasPassed ? AnyShapeStyle(.secondary) : AnyShapeStyle(slot.prayer.tint))
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(slot.prayer.localizedName)
            Spacer(minLength: 8)
            Text(slot.time)
                .monospacedDigit()
        }
        .font(slot.isActive ? .body.weight(.semibold) : .body)
        .foregroundStyle(slot.hasPassed ? .secondary : .primary)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background {
            if slot.isActive {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.quaternary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(slot.isActive ? .isSelected : [])
    }
}

// MARK: Boxes

struct PrayerTilesRow: View {
    let slots: [PrayerSlot]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(slots) { slot in
                VStack(spacing: 6) {
                    Text(slot.prayer.localizedName)
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Image(systemName: slot.prayer.systemImage)
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(slot.hasPassed ? AnyShapeStyle(.secondary) : AnyShapeStyle(slot.prayer.tint))
                        .frame(height: 20)
                        .accessibilityHidden(true)
                    Text(slot.time)
                        .font(.body.weight(slot.isActive ? .semibold : .regular))
                        .monospacedDigit()
                }
                .foregroundStyle(slot.hasPassed ? .secondary : .primary)
                .padding(.vertical, 10)
                .padding(.horizontal, 2)
                .frame(maxWidth: .infinity)
                .background {
                    if slot.isActive {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(.quaternary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(slot.isActive ? .isSelected : [])
            }
        }
    }
}

// MARK: Cards

struct PrayerCard: View {
    let slot: PrayerSlot
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(slot.prayer.localizedName)
                Spacer(minLength: 8)
                Text(slot.time).monospacedDigit()
            }
            .font(slot.isActive ? .title2.weight(.semibold) : .title3.weight(.medium))

            if let state = slot.active, let countdown = slot.countdown(locale) {
                HStack(spacing: 12) {
                    PeriodProgress(value: state.progress, tint: .white)
                        .environment(\.colorScheme, .dark)
                    Text("\(countdown) \(L10n.text("label.remaining"))")
                        .font(.callout.weight(.medium))
                        .monospacedDigit()
                        .fixedSize()
                }
            }
        }
        .foregroundStyle(.white.opacity(slot.hasPassed ? 0.8 : 1))
        .shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
        .padding(.horizontal, 14)
        .frame(height: slot.isActive ? 84 : 46)
        // Times that have passed lose color but keep their contrast.
        .background { SkyScene(prayer: slot.prayer).saturation(slot.hasPassed ? 0.35 : 1) }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(slot.isActive ? .isSelected : [])
    }
}

// MARK: Sky

struct PrayerGridCell: View {
    let slot: PrayerSlot
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(slot.prayer.localizedName)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            Text(slot.time)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
            Spacer(minLength: 0)
            if let countdown = slot.countdown(locale) {
                Text(countdown)
                    .font(.callout.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                PeriodProgress(value: slot.active?.progress, tint: .white)
                    .environment(\.colorScheme, .dark)
            }
        }
        .foregroundStyle(.white.opacity(slot.hasPassed ? 0.8 : 1))
        .shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
        .padding(12)
        .frame(height: 116)
        // Times that have passed lose color but keep their contrast.
        .background { SkyScene(prayer: slot.prayer).saturation(slot.hasPassed ? 0.35 : 1) }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            if slot.isActive {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(0.7), lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(slot.isActive ? .isSelected : [])
    }
}
