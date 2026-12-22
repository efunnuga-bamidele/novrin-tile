import Foundation
import NovrinKit

/// What Tile can do to the window in front, apart from the user's own zones.
public enum Command: String, CaseIterable, Codable, Sendable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centreThird, rightThird, leftTwoThirds, rightTwoThirds
    case fill, centre, restore, nextScreen, previousScreen

    public static let groups: [(title: String, commands: [Command])] = [
        ("Halves", [.leftHalf, .rightHalf, .topHalf, .bottomHalf]),
        ("Quarters", [.topLeft, .topRight, .bottomLeft, .bottomRight]),
        ("Thirds", [.leftThird, .centreThird, .rightThird, .leftTwoThirds, .rightTwoThirds]),
        ("Whole window", [.fill, .centre, .restore, .nextScreen, .previousScreen]),
    ]

    public var title: String {
        switch self {
        case .leftHalf: "Left half"
        case .rightHalf: "Right half"
        case .topHalf: "Top half"
        case .bottomHalf: "Bottom half"
        case .topLeft: "Top left"
        case .topRight: "Top right"
        case .bottomLeft: "Bottom left"
        case .bottomRight: "Bottom right"
        case .leftThird: "Left third"
        case .centreThird: "Centre third"
        case .rightThird: "Right third"
        case .leftTwoThirds: "Left two thirds"
        case .rightTwoThirds: "Right two thirds"
        case .fill: "Fill the screen"
        case .centre: "Centre"
        case .restore: "Put back"
        case .nextScreen: "Next screen"
        case .previousScreen: "Previous screen"
        }
    }

    /// The part of the screen the window goes to, for the commands that have one.
    public var area: Area? {
        let third = 1.0 / 3
        return switch self {
        case .leftHalf: Area(0, 0, 0.5, 1)
        case .rightHalf: Area(0.5, 0, 0.5, 1)
        case .topHalf: Area(0, 0, 1, 0.5)
        case .bottomHalf: Area(0, 0.5, 1, 0.5)
        case .topLeft: Area(0, 0, 0.5, 0.5)
        case .topRight: Area(0.5, 0, 0.5, 0.5)
        case .bottomLeft: Area(0, 0.5, 0.5, 0.5)
        case .bottomRight: Area(0.5, 0.5, 0.5, 0.5)
        case .leftThird: Area(0, 0, third, 1)
        case .centreThird: Area(third, 0, third, 1)
        case .rightThird: Area(2 * third, 0, third, 1)
        case .leftTwoThirds: Area(0, 0, 2 * third, 1)
        case .rightTwoThirds: Area(third, 0, 2 * third, 1)
        case .fill: .whole
        case .centre, .restore, .nextScreen, .previousScreen: nil
        }
    }

    /// By the key's place, as in other window managers.
    var usualShortcut: KeyCombo {
        let key: UInt16 = switch self {
        case .leftHalf: 123
        case .rightHalf: 124
        case .topHalf: 126
        case .bottomHalf: 125
        case .topLeft: 32               // U I
        case .topRight: 34              // J K
        case .bottomLeft: 38
        case .bottomRight: 40
        case .leftThird: 2              // D F G
        case .centreThird: 3
        case .rightThird: 5
        case .leftTwoThirds: 14         // E T
        case .rightTwoThirds: 17
        case .fill: 36
        case .centre: 8
        case .restore: 51
        case .nextScreen: 124
        case .previousScreen: 123
        }
        return KeyCombo(keyCode: key, command: self == .nextScreen || self == .previousScreen, option: true, control: true)
    }
}
