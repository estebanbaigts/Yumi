import Foundation

// What the character is doing and the small emotes he shows, shared by the island (Mac) and
// the companion (iPhone). Kept apart from Island/IslandTypes.swift so the iPhone needs nothing else.

// MARK: - Bot State

enum BotState: String, CaseIterable {
    case idle, working, thinking, searching
    case approval, question, error, finished
    case ratelimit, sleeping, dizzy
}

// MARK: - Bot Emote

enum BotEmote: String, CaseIterable {
    case love, surprised, proud, wink, yawn, happy, annoyed
}
