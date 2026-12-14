import Foundation

enum MeasurementUnit: String, Codable, CaseIterable, Identifiable {
    case ml, oz, dash, bsp, piece, part, leaf, fill, none

    var id: String { rawValue }

    var takesAmount: Bool { self != .fill }

    var localizedName: String {
        switch self {
        case .ml:    return "ml"
        case .oz:    return "oz"
        case .dash:  return String(localized: "Dash",     comment: "Measurement unit")
        case .bsp:   return String(localized: "Bar spoon", comment: "Measurement unit")
        case .piece: return String(localized: "Piece",    comment: "Measurement unit")
        case .part:  return String(localized: "Part",     comment: "Measurement unit")
        case .leaf:  return String(localized: "Leaf",     comment: "Measurement unit")
        case .fill:  return String(localized: "Fill",     comment: "Measurement unit")
        case .none:  return String(localized: "–",        comment: "Measurement unit — no unit")
        }
    }

    /// "2 dashes", "1,5 Barlöffel". The amount is passed twice: formatted for
    /// display, and as a Double that picks the plural form in each language.
    private func displayText(for value: Double) -> String {
        let number = value.formatted(.number.precision(.fractionLength(0...2)))
        switch self {
        case .ml:    return "\(number) ml"
        case .oz:    return "\(number) oz"
        case .dash:  return String(localized: "amount.dash \(number) \(value)", comment: "Recipe amount: formatted number, then a plural selector")
        case .bsp:   return String(localized: "amount.bsp \(number) \(value)", comment: "Recipe amount: formatted number, then a plural selector")
        case .piece: return String(localized: "amount.piece \(number) \(value)", comment: "Recipe amount: formatted number, then a plural selector")
        case .part:  return String(localized: "amount.part \(number) \(value)", comment: "Recipe amount: formatted number, then a plural selector")
        case .leaf:  return String(localized: "amount.leaf \(number) \(value)", comment: "Recipe amount: formatted number, then a plural selector")
        case .fill:  return localizedName
        case .none:  return number
        }
    }

    /// The amount as shown in ingredient lists, or nil when there's nothing to show.
    /// "Fill" has no number, so it shows its label even without an amount.
    func amountLabel(_ amount: Double?) -> String? {
        if self == .fill { return localizedName }
        guard let amount, amount > 0 else { return nil }
        return displayText(for: amount)
    }
}
