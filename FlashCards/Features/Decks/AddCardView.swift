//
//  AddCardView.swift
//  FlashCards
//
//  Created by Thành Phước Nguyễn on 19/11/26.
//

import SwiftUI
import Translation

struct AddCardView: View {
    let deckName: String
    let primaryLangCode: String?
    let onSave: (Flashcard) -> Void
    let onSaveAll: (([Flashcard]) -> Void)?
    @State private var drafts: [CardDraft]
    private let isEditing: Bool
    
    @Environment(\.dismiss) private var dismiss
    
    init(
        deckName: String,
        primaryLangCode: String?,
        card: Flashcard? = nil,
        onSave: @escaping (Flashcard) -> Void,
        onSaveAll: (([Flashcard]) -> Void)? = nil
    ) {
        self.deckName = deckName
        self.primaryLangCode = primaryLangCode
        self.onSave = onSave
        self.onSaveAll = onSaveAll
        self.isEditing = card != nil
        _drafts = State(initialValue: [CardDraft(
            front: card?.front ?? "",
            back: card?.back ?? "",
            vocabType: card?.vocabType,
            pronunciation: card?.pronunciation ?? ""
        )])
        
    }
    
    private var allowMultipleCards: Bool {
        !isEditing && onSaveAll != nil
    }
    
    private var canSave: Bool {
        !drafts.isEmpty && drafts.allSatisfy(\.isValid)
    }
    
    private func save() {
        guard canSave, let firstDraft = drafts.first else { return }
        
        if allowMultipleCards, let onSaveAll {
            onSaveAll(drafts.map { makeCard(from: $0) })
        } else {
            onSave(makeCard(from: firstDraft))
        }
        
        dismiss()
    }
    
    private func makeCard(from draft: CardDraft) -> Flashcard {
        let card = Flashcard(
            front: draft.trimmedFront,
            back: draft.trimmedBack,
            pronunciation: draft.pronunciation
        )
        card.vocabType = draft.vocabType
        
        return card
    }
    
    var body: some View {
        NavigationStack {
            Form {
                formFields
            }
            .navigationTitle(isEditing ? "Edit Card" :"Add Card")
            .toolbar {
                toolBarItems
            }
        }
        
    }
    
    @ToolbarContentBuilder
    private var toolBarItems: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction){
            Button("Cancel") {
                dismiss()
            }
        }
        
        ToolbarItem(placement: .confirmationAction) {
            Button(allowMultipleCards ? "Save All" : "Save", action: save)
                .disabled(!canSave)
        }
    }
    
    @ViewBuilder
    private func frontInput(for draft: Binding<CardDraft>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Front")
                .font(.subheadline.weight(.semibold))
            
            PreferredKeyboardField(text: draft.front, placeholder: "e.g. 水", langCode: primaryLangCode)
                .frame(minHeight: 44)
                .accessibilityLabel("Front")
        }
        .padding(.vertical, 4)
    }
    
    @ViewBuilder
    private func pronunciationInput(for draft: Binding<CardDraft>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pronunciation")
                .font(.subheadline.weight(.semibold))

            TextField("Enter Pronunciation", text: draft.pronunciation)
                .accessibilityLabel("Pronunciation")
        }
        .padding(.vertical, 4)
    }
    
    @ViewBuilder
    private func backInput(for draft: Binding<CardDraft>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Back")
                .font(.subheadline.weight(.semibold))
            
            ZStack(alignment: .topLeading) {
                if draft.back.wrappedValue.isEmpty {
                    Text("Pinyin, meaning, or notes")
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextEditor(text: draft.back)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 80)
                    .accessibilityLabel("Back")
            }
        }
        .padding(.vertical, 4)
    }
    
    @ViewBuilder
    private func vocabTypePicker(for draft: Binding<CardDraft>) -> some View {
        Picker("Vocabulary type", selection: draft.vocabType) {
            Text("Unspecified").tag(nil as VocabType?)
            
            ForEach(VocabType.allCases, id: \.self) { type in
                Text(type.rawValue.capitalized)
                    .tag(Optional(type))
            }
        }
    }
    
    @ViewBuilder
    private func removeCardButton(for card: CardDraft) -> some View {
        if allowMultipleCards && drafts.count > 1 {
            Button("Remove Card", role: .destructive) {
                let id = card.id
                drafts.removeAll { $0.id == id }
            }
        }
    }
    
    @ViewBuilder
    private var addAnotherCardBtn: some View {
        if allowMultipleCards {
            Button("Add Another Card", systemImage: "plus") {
                drafts.append(CardDraft())
            }
        }
    }
    
    @ViewBuilder
    private var formFields: some View {
        ForEach($drafts) { $draft in
            let number = (drafts.firstIndex { $0.id == draft.id } ?? 0) + 1
            Section {
                frontInput(for: $draft)
                
                pronunciationInput(for: $draft)
                
                backInput(for: $draft)
                
                vocabTypePicker(for: $draft)
                
                removeCardButton(for: draft)
            } header: {
                Text(allowMultipleCards ? "Card \(number)" : "Card")
            } footer: {
                if number == 1 {
                    Text("Deck · \(deckName)")
                }
            }
        }
        
        addAnotherCardBtn
    }
}


#Preview {
    var cards: [Flashcard] = []
    AddCardView(
        deckName: "Chinese Basics",
        primaryLangCode: "zh-Hans",
        onSave: {card in
            cards.append(card)
        },
    )
}

#Preview("Save all") {
    var cards: [Flashcard] = []
    AddCardView(
        deckName: "New",
        primaryLangCode: "zh-Hans",
        onSave: {card in
            cards.append(card)
        },
        onSaveAll: { addCards in
            cards.append(contentsOf: addCards)
        }
    )
}

#Preview("Edit card") {
    AddCardView(
        deckName: "Chinese Basics",
        primaryLangCode: "zh-Hans",
        card: Flashcard(front: "水", back: "shuǐ\nwater"),
        onSave: { _ in }
    )
}
