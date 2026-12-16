import K12StackCore
import SwiftUI

/// A "Where" row that names a campus. When the district recorded its address or map point, a tap opens Apple Maps
/// with driving directions; the address shows under the place.
struct CampusPlaceRow: View {
    let label: LocalizedStringKey
    let place: String
    let campus: Campus?

    var body: some View {
        if let campus, campus.canGiveDirections {
            Button {
                Directions.open(to: campus)
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(label)
                        .foregroundStyle(.primary)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(place)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                        if let address = campus.address {
                            Text(address)
                                .font(.footnote)
                                .foregroundStyle(.tint)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityHint(Text("Opens Apple Maps with directions"))
        } else {
            LabeledContent(label, value: place)
        }
    }
}
