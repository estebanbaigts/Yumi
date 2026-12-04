import Foundation
import Testing

// What the iPhone widgets read of Yumi (docs/plan-compagnon-iphone.md, step 8).

private let start = Date(timeIntervalSince1970: 1_796_000_000)

private func snapshot(_ needs: Needs, asleep: Bool = false) -> YumiCompanionSnapshot {
    YumiCompanionSnapshot(takenAt: start, needs: needs, asleep: asleep, level: 4, xp: 10, xpNeeded: 80,
                          stage: "Enfant", craving: nil, streak: 3, coins: 50, anecdoteEmoji: "🐙",
                          anecdoteTitle: "La pieuvre a trois cœurs", anecdoteRead: false, quizWaiting: false)
}

@Suite struct CompanionSnapshotTests {
    @Test func faceFollowsTheMostPressingState() {
        var needs = Needs()
        #expect(YumiCompanionSnapshot.face(for: needs, asleep: false) == "happy")
        #expect(YumiCompanionSnapshot.face(for: needs, asleep: true) == "asleep")
        needs.hunger = 10
        #expect(YumiCompanionSnapshot.face(for: needs, asleep: false) == "hungry")
        needs.health = 40
        #expect(YumiCompanionSnapshot.face(for: needs, asleep: false) == "unwell")
        needs.mood = 10
        #expect(YumiCompanionSnapshot.face(for: needs, asleep: false) == "sulking")
        // Asleep wins over everything
        #expect(YumiCompanionSnapshot.face(for: needs, asleep: true) == "asleep")
    }

    @Test func everyFaceHasAPicture() {
        var all = Set<String>()
        var needs = Needs()
        all.insert(YumiCompanionSnapshot.face(for: needs, asleep: true))
        all.insert(YumiCompanionSnapshot.face(for: needs, asleep: false))
        needs.hunger = 5; all.insert(YumiCompanionSnapshot.face(for: needs, asleep: false))
        needs.health = 30; all.insert(YumiCompanionSnapshot.face(for: needs, asleep: false))
        needs.mood = 5; all.insert(YumiCompanionSnapshot.face(for: needs, asleep: false))
        #expect(all == Set(YumiCompanionSnapshot.faces))
    }

    @Test func projectionMatchesTheGame() {
        let shot = snapshot(Needs())
        let later = start.addingTimeInterval(3 * 3600)
        var expected = Needs()
        expected.pass(3 * 3600, asleep: false)
        let projected = shot.needs(at: later)
        #expect(abs(projected.hunger - expected.hunger) < 0.001)
        #expect(abs(projected.mood - expected.mood) < 0.001)
        #expect(projected.hunger < Needs().hunger)
        // Before the snapshot, nothing changes
        #expect(shot.needs(at: start.addingTimeInterval(-600)) == Needs())
    }

    @Test func heWakesUpOnceRested() {
        var tired = Needs()
        tired.sleep = 70
        let shot = snapshot(tired, asleep: true)
        #expect(shot.asleep(at: start.addingTimeInterval(3600)))
        // 12 points an hour: rested after 2 h 30
        #expect(!shot.asleep(at: start.addingTimeInterval(4 * 3600)))
        let awake = shot.needs(at: start.addingTimeInterval(4 * 3600))
        #expect(awake.sleep < 100)
    }

    @Test func roundTripsThroughJSON() throws {
        let shot = snapshot(Needs(), asleep: true)
        let data = try JSONEncoder().encode(shot)
        #expect(try JSONDecoder().decode(YumiCompanionSnapshot.self, from: data) == shot)
    }
}
