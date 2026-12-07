//
//  FlashCard.swift
//  FlashCards
//
//  Created by Thành Phước Nguyễn on 19/11/26.
//
import Foundation
import SwiftData

@Model
final class Flashcard {
    var backupID: UUID?
    var front: String
    var back: String
    var pronunciation: String? = nil
    var vocabTypeRawVal: String? = nil
    var createdAt: Date? = nil
    
    var vocabType: VocabType? {
        get {
            vocabTypeRawVal.flatMap {VocabType(rawValue: $0)}
        }
        
        set {
            vocabTypeRawVal = newValue?.rawValue
        }
    }
    
    var nextReviewAt: Date?
    var intervalDays: Int?
    
    var deck: Deck?
    
    init(front: String, back: String, pronunciation: String? = nil) {
        self.backupID = UUID()
        self.front = front
        self.back = back
        self.pronunciation = pronunciation
        self.createdAt = .now
    }
    
    func isDue(at date: Date) -> Bool {
        guard let nextReviewAt else { return true }
        
        return nextReviewAt <= date
    }
}
