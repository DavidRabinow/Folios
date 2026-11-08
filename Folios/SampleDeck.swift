import Foundation

enum SampleDeck {
    static func fieldNotes() -> FoliosDeck {
        // Prefer the approved preview export so native and browser stay aligned.
        if let url = Bundle.main.url(forResource: "FieldNotes", withExtension: "folios"),
           let data = try? Data(contentsOf: url),
           let deck = try? FoliosCodec.decode(data) {
            return deck
        }
        return programmaticFieldNotes()
    }

    static func programmaticFieldNotes() -> FoliosDeck {
        let ink = "#223b32"
        let secondary = "#506052"
        let lime = "#e0edaa"
        let cream = "#f5f1e3"
        let pine = "#183f34"
        let art = FieldNotesArtwork.dataURL

        func tag(_ value: String, x: CGFloat = 65, y: CGFloat = 65, col: String = pine) -> FoliosElement {
            .make(.text, x: x, y: y, w: 520, h: 38) {
                $0.text = value; $0.size = 21; $0.bold = true; $0.color = col
            }
        }
        func foot(_ value: String, col: String = secondary) -> FoliosElement {
            .make(.text, x: 65, y: 647, w: 540, h: 30) {
                $0.text = value; $0.size = 17; $0.bold = true; $0.color = col
            }
        }
        func rule(y: CGFloat, col: String = "#a9b1a2", w: CGFloat = 546) -> FoliosElement {
            .make(.line, x: 65, y: y, w: w, h: 3) {
                $0.stroke = col; $0.strokeWidth = 2
            }
        }

        return FoliosDeck(version: 1, title: "Field Notes", slides: [
            .blank(background: cream, elements: [
                .make(.image, x: 643, y: 0, w: 677.65, h: 720) { $0.src = art },
                tag("F I E L D W O R K   /   0 1"),
                rule(y: 118),
                .make(.text, x: 62, y: 195, w: 575, h: 245) {
                    $0.text = "Field\nNotes"; $0.font = "Georgia"; $0.size = 116; $0.color = ink
                },
                .make(.text, x: 68, y: 487, w: 540, h: 100) {
                    $0.text = "A closer look at the places\nwe pass every day."; $0.size = 31; $0.color = secondary
                },
                rule(y: 625),
                foot("AN OBSERVATION PROJECT")
            ], notes: "Introduce the project. Start with a place everyone in the room knows."),
            .blank(background: pine, elements: [
                .make(.image, x: 0, y: -266, w: 1280, h: 1360) { $0.src = art },
                .make(.rect, x: 63, y: 458, w: 600, h: 197) { $0.fill = pine },
                .make(.text, x: 85, y: 480, w: 560, h: 150) {
                    $0.text = "The familiar,\nseen again."; $0.font = "Georgia"; $0.size = 62; $0.color = cream
                },
                tag("0 2   /   O B S E R V E", col: cream)
            ], notes: "Give the room a moment to look before speaking."),
            .blank(background: lime, elements: [
                tag("0 3   /   T H E   M E T H O D"),
                .make(.text, x: 58, y: 149, w: 740, h: 401) {
                    $0.text = "15"; $0.font = "Georgia"; $0.size = 330; $0.color = pine
                },
                .make(.text, x: 765, y: 306, w: 445, h: 100) {
                    $0.text = "minutes"; $0.font = "Georgia"; $0.size = 78; $0.color = pine
                },
                .make(.text, x: 770, y: 430, w: 465, h: 120) {
                    $0.text = "in one place, with enough time\nto notice what changes."; $0.size = 31; $0.color = pine
                },
                rule(y: 622, col: pine, w: 1150),
                foot("ONE PLACE. ONE NOTEBOOK.", col: pine)
            ], notes: "Explain why we chose a 15-minute observation window."),
            .blank(background: cream, elements: [
                tag("0 4   /   W H A T   T O   N O T E"),
                .make(.text, x: 64, y: 143, w: 1150, h: 115) {
                    $0.text = "Read the landscape."; $0.font = "Georgia"; $0.size = 77; $0.color = ink
                },
                rule(y: 282, w: 1150),
                .make(.text, x: 65, y: 329, w: 520, h: 68) {
                    $0.text = "01 / Patterns"; $0.font = "Georgia"; $0.size = 51; $0.color = ink
                },
                .make(.text, x: 66, y: 420, w: 520, h: 170) {
                    $0.text = "Where do people stop?\nWhich paths repeat?\nWhat changes over time?"; $0.size = 34; $0.color = secondary
                },
                .make(.text, x: 670, y: 329, w: 520, h: 68) {
                    $0.text = "02 / Details"; $0.font = "Georgia"; $0.size = 51; $0.color = ink
                },
                .make(.text, x: 671, y: 420, w: 520, h: 170) {
                    $0.text = "Record a sound, a color,\nor a small thing you would\nusually walk past."; $0.size = 34; $0.color = secondary
                },
                rule(y: 625, w: 1150),
                foot("THE OBSERVATION SHEET")
            ], notes: "Use one example for each column."),
            .blank(background: pine, elements: [
                tag("0 5   /   Y O U R   T U R N", col: lime),
                rule(y: 120, col: "#82a78e", w: 1150),
                .make(.text, x: 60, y: 180, w: 1100, h: 325) {
                    $0.text = "What did\nyou notice?"; $0.font = "Georgia"; $0.size = 135; $0.color = cream
                },
                rule(y: 610, col: "#82a78e", w: 1150),
                foot("FIELD NOTES  /  END", col: lime),
                .make(.ellipse, x: 1100, y: 544, w: 102, h: 102) { $0.fill = lime }
            ], notes: "Invite everyone to share one detail.")
        ])
    }
}
