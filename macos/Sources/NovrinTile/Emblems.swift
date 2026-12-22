import NovrinUI

extension Emblem {
    static let tile = Emblem(light: 0xB4FFF2, middle: 0x2AA195, dark: 0x0B4048, body: Emblem.square, marks: [
        .init("M70 62h38a8 8 0 0 1 8 8v100a8 8 0 0 1-8 8H70a8 8 0 0 1-8-8V70a8 8 0 0 1 8-8Z"),
        .init("M136 62h34a8 8 0 0 1 8 8v34a8 8 0 0 1-8 8h-34a8 8 0 0 1-8-8V70a8 8 0 0 1 8-8Z", opacity: 0.8),
        .init("M136 128h34a8 8 0 0 1 8 8v34a8 8 0 0 1-8 8h-34a8 8 0 0 1-8-8v-34a8 8 0 0 1 8-8Z", opacity: 0.6),
    ])
    static let zones = Emblem(light: 0xE3D6FF, middle: 0x6A3FE6, dark: 0x25107A, body: Emblem.circle, marks: [
        .init("M74 78h92a8 8 0 0 1 8 8v68a8 8 0 0 1-8 8H74a8 8 0 0 1-8-8V86a8 8 0 0 1 8-8Z", stroke: 10),
        .init("M106 80v80", stroke: 10, opacity: 0.8),
    ])
    static let keys = Emblem(light: 0xFFE3A5, middle: 0xD26A1D, dark: 0x6B2409, body: Emblem.diamond, marks: [
        .init("M82 88h76a12 12 0 0 1 12 12v40a12 12 0 0 1-12 12H82a12 12 0 0 1-12-12v-40a12 12 0 0 1 12-12Z", stroke: 10),
        .init("M100 134h40", stroke: 10, opacity: 0.8),
    ])
}
