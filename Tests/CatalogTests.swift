import Foundation
import Testing
import UIKit
@testable import Jalon

struct CatalogTests {
    @MainActor
    @Test func presetsHaveUniqueIDsAndUsableSymbols() {
        let presets = Catalog.bundled.presets
        #expect(Set(presets.map(\.id)).count == presets.count)
        let missing = presets.filter { UIImage(systemName: $0.icon) == nil }.map(\.icon)
        #expect(missing.isEmpty)
        let invalidTargets = presets.filter { preset in
            guard let target = preset.weeklyTarget else { return false }
            return preset.mode != .activity || !(1...99).contains(target)
        }
        #expect(invalidTargets.isEmpty)
    }

    @Test func activityGroupsAndEntryPromptsAreAvailable() throws {
        let presets = Catalog.bundled.presets
        let activities = presets.filter { $0.mode == .activity }
        #expect(Set(activities.compactMap(\.category)) == Set(Preset.Category.allCases))
        #expect(activities.count == 29)

        let alcohol = try #require(presets.first { $0.id == "alcohol" })
        #expect(alcohol.prompts.map(\.kind) == [.choice, .quantity])
        #expect(alcohol.prompts.last?.showsDrinkCount == true)
        let swimming = try #require(activities.first { $0.id == "swimming" })
        #expect(swimming.prompts.first?.unit == "m")
        let bedtime = try #require(activities.first { $0.id == "bedtime" })
        #expect(bedtime.prompts.isEmpty)
    }

    @Test func legacyDrinkPromptStillShowsTheDrinkCount() throws {
        let fixture = Data(#"{"kind":"quantity","title":"Drink count","unit":"verres"}"#.utf8)
        let prompt = try JSONDecoder().decode(Prompt.self, from: fixture)
        #expect(prompt.showsDrinkCount)
    }
}
