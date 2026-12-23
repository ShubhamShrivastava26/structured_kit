import Foundation
import Testing

struct RunnerTests {
  @Test func appUsesNoStoryboards() {
    #expect(Bundle.main.object(forInfoDictionaryKey: "UIMainStoryboardFile") == nil)
    #expect(Bundle.main.object(forInfoDictionaryKey: "UILaunchStoryboardName") == nil)
  }
}
