import Testing
@testable import NoraPluginUI

@Suite("Nora's controls")
struct NoraPluginUITests {
    @Test("A settings page keeps a readable width centred in a wide pane")
    func margins() {
        #expect(NoraSettingsLayout.sideMargin(paneWidth: 600) == 0)
        #expect(NoraSettingsLayout.sideMargin(paneWidth: 900) == 0)
        #expect(NoraSettingsLayout.sideMargin(paneWidth: 1300) == 200)
    }

    @Test("A number field takes digits only, as many as the range's end has")
    func typing() {
        #expect(NoraNumberEntry.accept("1a2", current: 5, range: 1 ... 100)?.text == "12")
        #expect(NoraNumberEntry.accept("12345", current: 5, range: 1 ... 100)?.text == "123")
        #expect(NoraNumberEntry.accept("42", current: 5, range: 1 ... 100)?.value == 42)
        #expect(NoraNumberEntry.accept("500", current: 5, range: 1 ... 100) == nil)
        #expect(NoraNumberEntry.accept("5", current: 5, range: 1 ... 100) == nil)
    }

    @Test("Leaving a number field settles on the nearest end, or the last value when empty")
    func leaving() {
        #expect(NoraNumberEntry.commit("500", current: 5, range: 1 ... 100) == 100)
        #expect(NoraNumberEntry.commit("0", current: 5, range: 1 ... 100) == 1)
        #expect(NoraNumberEntry.commit("", current: 5, range: 1 ... 100) == 5)
        #expect(NoraNumberEntry.commit("37", current: 5, range: 1 ... 100) == 37)
    }
}
