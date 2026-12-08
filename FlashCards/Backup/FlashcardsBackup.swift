//
//  FlashcardBackup.swift
//  FlashCards
//
//  Created by Thành Phước Nguyễn on 20/11/26.
//

import Foundation

struct FlashcardsBackup: Codable {
    let version: Int
    let decks: [DeckSnapshot]
    
    init(decks: [Deck]) {
        version = 2
        self.decks = decks.map { deck in
            DeckSnapshot(
                backupID: deck.backupID,
                name: deck.name,
                primaryLanguageCode: deck.primaryLanguageCode,
                createdAt: deck.createdAt,
                cards: deck.cards.map { card in
                    CardSnapshot(
                        backupID: card.backupID,
                        front: card.front,
                        back: card.back,
                        pronunciation: card.pronunciation,
                        vocabTypeRawVal: card.vocabTypeRawVal,
                        nextReviewAt: card.nextReviewAt,
                        intervalDays: card.intervalDays,
                        createdAt: card.createdAt
                    )
                }
            )
        }
    }
    
    struct DeckSnapshot: Codable {
        let backupID: UUID?
        let name: String
        let primaryLanguageCode: String?
        let createdAt: Date
        let cards: [CardSnapshot]
    }
    
    struct CardSnapshot: Codable {
        let backupID: UUID?
        let front: String
        let back: String
        let pronunciation: String?
        let vocabTypeRawVal: String?
        let nextReviewAt: Date?
        let intervalDays: Int?
        let createdAt: Date?
    }
}
