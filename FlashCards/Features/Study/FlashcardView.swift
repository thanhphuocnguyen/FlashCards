//
//  FlashcardView.swift
//  FlashCards
//
//  Created by Thành Phước Nguyễn on 22/11/26.
//

import SwiftUI

struct FlashcardView: View, Animatable {
    @State private var wordTyped = ""
    @State private var focusedField = false
    
    @ScaledMetric(relativeTo: .body) private var typingFieldHeight: CGFloat = 44
    
    let typeTheWord: Bool
    let front: String
    let back: String
    let pronunciation: String?
    let inReversed: Bool
    let primaryLangCode: String?
    let isFlipped: Bool
    var onFlip: (() -> Void)?
    let reduceMotion: Bool
    var angle: Double
    
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    
    init(
        typeTheWord: Bool? = nil,
        front: String,
        back: String,
        pronunciation: String? = nil,
        inReversed: Bool = false,
        primaryLangCode: String? = nil,
        angle: Double = 0,
        isFlipped: Bool = false,
        onFlip: (() -> Void)? = nil,
        reduceMotion: Bool = false
    ) {
        self.typeTheWord = typeTheWord ?? false
        self.front = front
        self.back = back
        self.pronunciation = pronunciation
        self.inReversed = inReversed
        self.primaryLangCode = primaryLangCode
        self.angle = angle
        self.onFlip = onFlip
        self.isFlipped = isFlipped
        self.onFlip = onFlip
        self.reduceMotion = reduceMotion
    }
    
    var body: some View {
        let showAnswer = angle >= 90
        let isShowInRevesed = inReversed || typeTheWord == true
        
        ZStack {
            face(
                "Prompt",
                text: isShowInRevesed ? back : front,
                font: isShowInRevesed ? .title2 : .largeTitle,
                subtext: pronunciation
            )
            .opacity(showAnswer ? 0 : 1)
            .allowsHitTesting(!showAnswer)
            .accessibilityHidden(showAnswer)
            
            face(
                "Answer",
                text: !isShowInRevesed ? back : front,
                font: !isShowInRevesed ? .title2 : .largeTitle,
                subtext: nil
            )
            .rotation3DEffect(
                .degrees(180),
                axis: (x: 0, y: 1, z: 0)
            )
            .opacity(showAnswer ? 1 : 0)
            .allowsHitTesting(showAnswer)
            .accessibilityHidden(!showAnswer)
        }
        .rotation3DEffect(
            .degrees(angle),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.5
        )
        .onChange(of: showAnswer) { _, revealed in
            if revealed {
                focusedField = false
            }
        }
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.32),
            value: isFlipped
        )
        .onTapGesture {
            guard !typeTheWord || angle >= 90 else {
                return
            }
            onFlip?()
        }
        .transition(
            reduceMotion ? .identity : .asymmetric(
                insertion: .move(edge: .trailing),
                removal: .move(edge: .leading)
            )
        )
    }
    
    private func face(
        _ title: String,
        text: String,
        font: Font,
        subtext: String?
    ) -> some View {
        let isAnswer = title == "Answer"
        
        return  VStack(spacing: 12) {
            Text(isAnswer ? title : (typeTheWord == true ? "Type the word" : "Prompt"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            
            Text(text)
                .font(font)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            
            if let subtext, !subtext.isEmpty {
                Text(subtext)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            if typeTheWord == true {
                if !isAnswer {
                    PreferredKeyboardField(
                        text: $wordTyped,
                        placeholder: "Input your answer",
                        langCode: primaryLangCode,
                        textStyle: .title3,
                        alignment: .center,
                        autocapitalization: .none,
                        autocorrection: .no,
                        fieldLabel: "Your answer",
                        isFocused: $focusedField
                    )
                    .frame(height: typingFieldHeight)
                    .frame(maxWidth: 300)
                    .padding(12)
                    .background(
                        Color(uiColor: .systemBackground),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(.secondary.opacity(0.25))
                            .allowsHitTesting(false)
                    }
                    .onAppear {
                        focusedField = true
                    }
                } else  {
                    answerFeedback
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 220)
        .background {
            RoundedRectangle(cornerRadius: 24.0)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                .overlay {
                    RoundedRectangle(cornerRadius: 24.0)
                        .fill(Color.accentColor.opacity(isAnswer ? 0.10 : 0))
                }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(
                    isAnswer ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.18),
                    lineWidth: 1.0
                )
        }
    }
    
    private var answerFeedback: some View {
        let entered = wordTyped.trimmingCharacters(in: .whitespacesAndNewlines)
        let answer = front
        let expected = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = entered.compare(expected, options: .caseInsensitive) == .orderedSame
        
        return Label(
            entered.isEmpty ? "No answer entered" : (matches ? "Correct" : "Incorrect"),
            systemImage: entered.isEmpty ? "minus.circle" :
                (matches ? "checkmark.circle.fill" : "xmark.circle")
        )
        .font(.subheadline.weight(.medium))
        .foregroundStyle(matches && !entered.isEmpty ? Color.green : Color.secondary)
    }
}
#Preview {
    @Previewable @State var isFlipped = false
    @Previewable @State var wordTyped = ""
    VStack(spacing: 20) {
        FlashcardView(
            typeTheWord: false,
            front: "水",
            back: "shuǐ\nwater",
            pronunciation: "Hello",
            primaryLangCode: "zh-Hans",
            angle: isFlipped ? 180 : 0,
            isFlipped: isFlipped,
            onFlip: {
                isFlipped.toggle()
            }
        )
        .animation(.easeInOut(duration: 0.35), value: isFlipped)
        
        Button(isFlipped ? "Show prompt" : "Show answer") {
            isFlipped.toggle()
        }
    }
    .padding()
}

#Preview("Type the word") {
    @Previewable @State var isFlipped = false
    @Previewable @State var wordTyped = ""
    VStack(spacing: 20) {
        FlashcardView(
            typeTheWord: true,
            front: "水",
            back: "shuǐ\nwater",
            pronunciation: "Hello",
            primaryLangCode: "zh-Hans",
            angle: isFlipped ? 180 : 0,
            isFlipped: isFlipped,
            onFlip: {
                isFlipped.toggle()
            }
        )
        .animation(.easeInOut(duration: 0.35), value: isFlipped)
        
        Button(isFlipped ? "Show prompt" : "Show answer") {
            isFlipped.toggle()
        }
    }
    .padding()
}

#Preview("In reversed") {
    @Previewable @State var isFlipped = false
    @Previewable @State var wordTyped = ""
    
    VStack(spacing: 20) {
        FlashcardView(
            front: "水",
            back: "shuǐ\nwater",
            inReversed: true,
            primaryLangCode: "zh-Hans",
            angle: isFlipped ? 180 : 0,
            isFlipped: isFlipped,
            onFlip: {
                isFlipped.toggle()
            }
        )
        .animation(.easeInOut(duration: 0.35), value: isFlipped)
        
        Button(isFlipped ? "Show prompt" : "Show answer") {
            isFlipped.toggle()
        }
    }
    .padding()
}
