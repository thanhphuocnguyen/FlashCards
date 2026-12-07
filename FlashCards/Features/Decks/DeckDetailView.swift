//
//  SwiftUIView.swift
//  FlashCards
//
//  Created by Thành Phước Nguyễn on 19/11/26.
//

import SwiftData
import SwiftUI
import Foundation
import UniformTypeIdentifiers

struct DeckDetailView: View {
    @Environment(\.modelContext) private var modelContext
    let deck: Deck
    
    @State private var cardToEdit: Flashcard?
    @State private var isAddCardOpen = false
    
    @State private var searchText = ""
    
    @State private var isRenamingDeck = false
    @State private var draftDeckName = ""
    
    @State private var cardToDelete: Flashcard?
    @State private var isConfirmingDelete = false
    
    @State private var isImportingBackup = false
    @State private var isShowingImportError = false
    
    @State private var currentPage = 0
    
    private let pageSize = 15
    
    @State private var isSelectingCards = false
    @State private var selectedCardIDs: Set<PersistentIdentifier> = []
    
    @State private var isShowingResetError = false
    @State private var resetErrorMessage = ""
    
    @State private var isConfirmingDeleteSelected = false
    @State private var isShowingDeleteError = false
    @State private var deleteErrorMessage = ""
    
    private func toggleSelect(for card: Flashcard) {
        let id = card.persistentModelID
        
        if selectedCardIDs.contains(id) {
            selectedCardIDs.remove(id)
        } else {
            selectedCardIDs.insert(id)
        }
    }
    
    private func selectAllCards() {
        selectedCardIDs = Set(visibleCards.map(\.persistentModelID))
    }
    
    private func endSelectionMode() {
        selectedCardIDs.removeAll()
        isSelectingCards = false
    }
    
    private func resetSelectedCards() {
        let now = Date.now
        
        for card in deck.cards {
            guard selectedCardIDs.contains(card.persistentModelID) else {
                continue
            }
            
            card.nextReviewAt = now
        }
        
        do {
            try modelContext.save()
            endSelectionMode()
        } catch {
            resetErrorMessage = error.localizedDescription
            isShowingResetError = true
        }
    }
    
    private var visibleCards: [Flashcard] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let sortedCards = deck.cards
            .enumerated()
            .sorted { lhs, rhs in
                let lhsDate = lhs.element.createdAt ?? .distantPast
                let rhsDate = lhs.element.createdAt ?? .distantPast
                
                if lhsDate == rhsDate {
                    return lhs.offset < rhs.offset
                }
                
                return lhsDate > rhsDate
            }
            .map { $0.element }
        
        guard !query.isEmpty else { return sortedCards }
        
        return sortedCards.filter { card in
            card.front.localizedCaseInsensitiveContains(query)
            || card.back.localizedCaseInsensitiveContains(query)
        }
    }
    
    private var pageCount: Int {
        max(1, (visibleCards.count+pageSize-1)/pageSize)
    }
    
    private var displayedPage: Int {
        min(currentPage, pageCount-1)
    }
    
    private var paginatedCards: [Flashcard] {
        let startIndex = displayedPage * pageSize
        let endIndex = min(startIndex+pageSize, visibleCards.count)
        
        guard startIndex < endIndex else {
            return []
        }
        
        return Array(visibleCards[startIndex..<endIndex])
    }
    
    private func deleteSelectedCards() {
        let cardsToDelete = deck.cards.filter {
            selectedCardIDs.contains($0.persistentModelID)
        }
        
        guard !cardsToDelete.isEmpty else { return }
        
        for card in cardsToDelete {
            modelContext.delete(card)
        }
        
        do {
            try modelContext.save()
            endSelectionMode()
        } catch {
            modelContext.rollback()
            deleteErrorMessage = error.localizedDescription
            isShowingDeleteError = true
        }
    }
    
    private func updateCard(_ card: Flashcard, with draft: Flashcard) {
        guard let index = deck.cards.firstIndex(where: { $0.id == card.id }) else { return }
        let card = deck.cards[index]
        card.front = draft.front
        card.back = draft.back
        card.vocabType = draft.vocabType
        card.pronunciation = draft.pronunciation
    }
    
    private func handleImportResult(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            do {
                try importBackup(from: url)
            } catch {
                print("Import failed: \(error)")
                isShowingImportError = true
            }
        case .failure(let error):
            print("File selection failed: \(error)")
            isShowingImportError = true
        }
    }
    
    private func importBackup(from url: URL) throws {
        guard url.startAccessingSecurityScopedResource() else {
            throw CocoaError(.fileReadNoPermission)
        }
        
        defer { url.stopAccessingSecurityScopedResource() }
        
        let content = try String(contentsOf: url, encoding: .utf8)
        
        let rows = content
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        
        guard rows.count > 1 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        
        let cards = rows.dropFirst().compactMap { row -> Flashcard? in
            let data = row.components(separatedBy: ",")
            
            guard data.count == 4 else {
                return nil
            }
            
            let front = data[0].trimmingCharacters(in: .whitespaces)
            let back = data[1].trimmingCharacters(in: .whitespaces)
            let pronunciation = data[2].trimmingCharacters(in: .whitespaces)
            let vocabType = data[3].trimmingCharacters(in: .whitespaces)
            
            guard !front.isEmpty, !back.isEmpty else {
                return nil
            }
            
            let card = Flashcard(front: front, back: back)
            card.vocabTypeRawVal = vocabType
            card.pronunciation = pronunciation
            return card
        }
        
        deck.cards.append(contentsOf: cards)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
    
    var body: some View {
        mainContent
            .sheet(item: $cardToEdit) { card in
                cardEditor(for: card)
            }
            .sheet(
                isPresented: $isAddCardOpen
            ) {
                addCardSheet
            }
            .fileImporter(
                isPresented: $isImportingBackup,
                allowedContentTypes: [.commaSeparatedText]
            ) { result in
                handleImportResult(result)
            }
            .alert(
                "Rename Deck",
                isPresented: $isRenamingDeck
            ) {
                renameDeckAlert
            }
            .alert(
                "Delete this card?",
                isPresented: $isConfirmingDelete,
                presenting: cardToDelete
            ) { card in
                deleteCardAlert(for: card)
            } message: { card in
                Text(card.front)
            }
            .alert(
                "Unable to Reset Cards",
                isPresented: $isShowingResetError
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(resetErrorMessage)
            }
            .alert(
                "Unable to Delete Cards",
                isPresented: $isShowingDeleteError
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteErrorMessage)
            }
            .onChange(of: searchText) { _, _ in
                currentPage = 0
                selectedCardIDs.removeAll()
            }
    }
    
    @ViewBuilder
    private var mainContent: some View {
        List {
            deckPrimaryLanguageSetting
            studySection
            cardsSection
        }
        .searchable(text: $searchText, prompt: "Search cards")
        .navigationTitle(deck.name)
        .toolbar {
            deckToolbar
        }
    }
    
    @ViewBuilder
    private var cardsSection: some View {
        Section {
            if deck.cards.isEmpty {
                Text("This deck has no cards yet.")
                    .foregroundStyle(.secondary)
                
            } else if visibleCards.isEmpty {
                Text("No matching cards.")
                    .foregroundStyle(.secondary)
                
            } else {
                cardRows
            }
        } header: {
            Text("Cards")
        } footer: {
            paginationControls
        }
    }
    
    @ViewBuilder
    private func cardRow(for card: Flashcard) -> some View {
        Button {
            if isSelectingCards {
                toggleSelect(for: card)
            } else {
                cardToEdit = card
            }

        } label: {
            HStack(spacing: 12) {
                if isSelectingCards {
                    cardCheckbox(for: card)
                }
                
                backText(for: card)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .swipeActions(allowsFullSwipe: false) {
            Button(role: .destructive) {
                cardToDelete = card
                isConfirmingDelete = true
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
    
    @ViewBuilder
    private var cardRows: some View {
        ForEach(paginatedCards) { card in
            cardRow(for: card)
        }
        .confirmationDialog(
            "Delete selected cards?",
            isPresented: $isConfirmingDeleteSelected,
            titleVisibility: .visible
        ) {
            Button(
                "Delete \(selectedCardIDs.count) Cards",
                role: .destructive,
                action: deleteSelectedCards
            )

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
    }
    
    @ViewBuilder
    private var renameDeckAlert: some View {
        TextField("Deck Name", text: $draftDeckName)
        Button("Cancel", role: .cancel) {}
        Button("Save") {
            let name = draftDeckName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                return
            }
            deck.name = name
        }
    }
    
    @ViewBuilder
    private func cardCheckbox(for card: Flashcard) -> some View {
        Image(systemName: selectedCardIDs.contains(card.persistentModelID) ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(
                selectedCardIDs.contains(card.persistentModelID) ? Color.accentColor : Color.secondary
            )
    }
    
    @ToolbarContentBuilder
    private var deckToolbar: some ToolbarContent {
        if isSelectingCards {
            ToolbarItem(placement: .topBarLeading) {
                Button("Select All", action: selectAllCards)
                    .disabled(visibleCards.isEmpty)
            }
            
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    endSelectionMode()
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                }
                .disabled(visibleCards.isEmpty)
            }
            
            ToolbarItemGroup(placement: .bottomBar) {
                Button {
                    resetSelectedCards()
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                }
                .disabled(selectedCardIDs.isEmpty)
                
                Spacer()
                
                Button(role: .destructive) {
                    isConfirmingDeleteSelected = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .disabled(selectedCardIDs.isEmpty)
            }
        } else {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("New Card", systemImage: "plus") {
                    isAddCardOpen = true
                }
                
                Menu {
                    Button(
                        "Select",
                        systemImage: "checkmark.circle"
                    ) {
                        selectedCardIDs.removeAll()
                        isSelectingCards = true
                    }
                    
                    Button(
                        "Rename Deck",
                        systemImage: "pencil"
                    ) {
                        draftDeckName = deck.name
                        isRenamingDeck = true
                    }
                    
                    Button(
                        "Import cards",
                        systemImage: "square.and.arrow.down"
                    ) {
                        isImportingBackup = true
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel("Deck actions")
            }
        }
        
    }
    
    @ViewBuilder
    private var paginationControls: some View {
        if visibleCards.count > pageSize {
            HStack {
                Button {
                    currentPage = max(displayedPage - 1, 0)
                } label: {
                    Label("Previous", systemImage: "chevron.left")
                }
                .disabled(displayedPage == 0)
                
                Spacer()
                
                Text("Page \(displayedPage + 1) of \(pageCount)")
                    .font(.footnote)
                    .monospacedDigit()
                
                Spacer()
                
                Button {
                    currentPage = min(displayedPage + 1, pageCount - 1)
                } label: {
                    Label("Next", systemImage: "chevron.right")
                }
                .disabled(displayedPage >= pageCount - 1)
            }
        }
    }
    
    @ViewBuilder
    private func cardEditor(for card: Flashcard) -> some View {
        AddCardView(
            deckName: deck.name,
            primaryLangCode: deck.primaryLanguageCode,
            card: card
        ) { draft in
            updateCard(card, with: draft)
        }
    }
    
    @ViewBuilder
    private var addCardSheet: some View {
        AddCardView(
            deckName: deck.name,
            primaryLangCode: deck.primaryLanguageCode,
            onSave: { card in
                deck.cards.append(card)
            },
            onSaveAll: { cards in
                deck.cards.append(contentsOf: cards)
            }
        )
    }
    
    @ViewBuilder
    private func deleteCardAlert(for card: Flashcard) -> some View {
        Button("Cancel", role: .cancel) {
            cardToDelete = nil
        }
        
        Button("Delete Card", role: .destructive) {
            modelContext.delete(card)
            cardToDelete = nil
        }
    }
    
    @ViewBuilder
    private func backText(for card: Flashcard) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(card.front)
                .font(.headline)
                .foregroundStyle(.primary)
            
            if let type = card.vocabType {
                Text(type.rawValue.capitalized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            let backDisplayText = card.back.split(whereSeparator: \.isNewline).joined(separator: " . ")
            Text(backDisplayText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
    
    @ViewBuilder
    private var deckPrimaryLanguageSetting: some View {
        Section("Deck Settings") {
            Picker("Primary Language", selection: Binding(
                get: { deck.primaryLanguage }, set: { deck.primaryLanguage = $0 }
            )) {
                Text("System Default").tag(nil as DeckLanguage?)
                
                ForEach(DeckLanguage.allCases, id: \.self) { lang in
                    Text(lang.title).tag(Optional(lang))
                }
            }
        }
    }
    
    @ViewBuilder
    private func studyActions(
        title: String,
        subtitle: String,
        icon: String
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 36, height: 36)
                .background(
                    Color.accentColor.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .accessibilityHidden(true)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
        }
        .padding(.vertical, 4)
    }
    
    @ViewBuilder
    private var studySection: some View {
        Section("Study") {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                let dueCount = deck.cards.filter { $0.isDue(at: context.date) }.count
                
                NavigationLink {
                    StudyView(cards: deck.cards, primaryLangCode: deck.primaryLanguageCode)
                        .navigationTitle(deck.name)
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    studyActions(
                        title: "Review due cards",
                        subtitle: dueCount == 1 ? "1 card ready" : "\(dueCount) cards ready",
                        icon: "clock"
                    )
                }
                .disabled(deck.cards.isEmpty)
            }
            
            NavigationLink {
                PracticeSetupView(cards: deck.cards, primaryLangCode: deck.primaryLanguageCode)
            } label: {
                studyActions(
                    title: "Practice All Cards",
                    subtitle: "Review schedules stay the same",
                    icon: "rectangle.stack"
                )
            }
            .disabled(deck.cards.isEmpty)
        }
        
    }
}

private struct DeckDetailPreview: View {
    @State private var deck = Deck(
        name: "Chinese Basics",
        cards: [Flashcard(front: "学", back: "xué\nto learn, to study", pronunciation: "Hello world")]
    )
    
    var body: some View {
        NavigationStack {
            DeckDetailView(deck: deck)
        }
    }
}

#Preview("Deck detail") {
    let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(
        for: Deck.self, Flashcard.self,
        configurations: configuration
    )
    
    let deck = Deck(
        name: "Chinese Basics",
        cards: [
            Flashcard(front: "学", back: "xué\nto learn", pronunciation: "xué"),
            Flashcard(front: "水", back: "shuǐ\nwater", pronunciation: "shuǐ"),
        ])
    container.mainContext.insert(deck)
    
    return NavigationStack {
        DeckDetailView(deck: deck)
    }
    .modelContainer(container)
}
