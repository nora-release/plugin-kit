import Foundation
import Testing
@testable import NoraPluginKit

@Suite("Nora's theme for a page")
struct NoraThemeTests {
    @Test("A colour is written #rrggbbaa and read back, with or without an opacity")
    func colours() throws {
        let color = NoraThemeColor(0x1A2B3C, alpha: 0.5)
        let data = try JSONEncoder().encode(color)
        #expect(String(decoding: data, as: UTF8.self) == ##""#1a2b3c80""##)
        let back = try JSONDecoder().decode(NoraThemeColor.self, from: data)
        #expect(back.rgb == 0x1A2B3C)
        #expect(abs(back.alpha - 128.0 / 255) < 0.001)
        let opaque = try JSONDecoder().decode(NoraThemeColor.self, from: Data(##""#FFFFFF""##.utf8))
        #expect(opaque == NoraThemeColor(0xFFFFFF))
    }

    @Test("A colour that is not hex is refused")
    func badColour() {
        #expect(throws: (any Error).self) { try JSONDecoder().decode(NoraThemeColor.self, from: Data(#""red""#.utf8)) }
        #expect(throws: (any Error).self) { try JSONDecoder().decode(NoraThemeColor.self, from: Data(##""#12345""##.utf8)) }
    }

    @Test("A theme round trips and is validated")
    func theme() throws {
        let theme = NoraTheme(id: "vitesse", name: "Vitesse", isDark: true,
                              colors: ["textPrimary": .init(0xDBD7CA), "accent": .init(0x4D9375)])
        try theme.validate()
        #expect(try JSONDecoder().decode(NoraTheme.self, from: JSONEncoder().encode(theme)) == theme)
        #expect(throws: (any Error).self) { try NoraTheme(id: "", name: "", isDark: false, colors: [:]).validate() }
        let many = Dictionary(uniqueKeysWithValues: (0 ... NoraTheme.maximumColors).map { ("c\($0)", NoraThemeColor(0)) })
        #expect(throws: (any Error).self) { try NoraTheme(id: "x", name: "x", isDark: false, colors: many).validate() }
    }

    @Test("A page draws Nora's colour once the theme comes, and the system's before")
    @MainActor
    func store() {
        let store = NoraThemeStore()
        #expect(store.color("accent") == nil)
        store.update(NoraTheme(id: "github", name: "GitHub", isDark: false, colors: ["accent": .init(0x0969DA)]))
        #expect(store.color("accent") != nil)
        #expect(store.color("missing") == nil)
    }
}
