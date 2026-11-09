import Foundation

/// Free editable starter decks (local, no network).
enum DemoDecks {
    struct Template: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let accent: String
        let badge: String
        let make: () -> FoliosDeck
    }

    /// Featured public demos — made by PresentDeck for anyone to open and edit.
    static let publicDemos: [Template] = [
        Template(
            id: "folios-field-notes",
            title: "Field Notes",
            subtitle: "Photo essay sample by PresentDeck",
            accent: "#183f34",
            badge: "Made by PresentDeck · Public demo",
            make: SampleDeck.fieldNotes
        ),
        Template(
            id: "folios-relay-stock",
            title: "Relay Stock",
            subtitle: "VC pitch deck",
            accent: "#0b8043",
            badge: "Made by PresentDeck · Public demo",
            make: { loadBundledPPTX(named: "Relay-Stock_VC-Pitch", title: "Relay Stock") }
        ),
        Template(
            id: "folios-market-hall",
            title: "Market Hall",
            subtitle: "Business proposal",
            accent: "#e37400",
            badge: "Made by PresentDeck · Public demo",
            make: { loadBundledPPTX(named: "Market-Hall_Business-Proposal", title: "Market Hall") }
        ),
        Template(
            id: "folios-stop-signal",
            title: "Stop Signal",
            subtitle: "Hackathon pitch",
            accent: "#1a73e8",
            badge: "Made by PresentDeck · Public demo",
            make: { loadBundledPPTX(named: "Stop-Signal_Hackathon", title: "Stop Signal") }
        )
    ]

    /// Simple starters (blank + light layouts).
    static let starters: [Template] = [
        Template(id: "blank", title: "Blank", subtitle: "16:9 clean start", accent: "#1a73e8", badge: "Starter", make: {
            FoliosDeck(version: 1, title: "Untitled presentation", slides: [FoliosDeck.layout("title")])
        }),
        Template(id: "pitch", title: "Startup Outline", subtitle: "5-slide outline", accent: "#0b8043", badge: "Starter", make: startupPitch),
        Template(id: "meeting", title: "Team Meeting", subtitle: "Agenda + notes", accent: "#e37400", badge: "Starter", make: teamMeeting)
    ]

    static var all: [Template] { publicDemos + starters }

    private static func loadBundledPPTX(named name: String, title: String) -> FoliosDeck {
        let candidates = [
            Bundle.main.url(forResource: name, withExtension: "pptx"),
            Bundle.main.url(forResource: name, withExtension: "pptx", subdirectory: "demos"),
            Bundle.main.resourceURL?.appendingPathComponent("demos/\(name).pptx"),
            Bundle.main.resourceURL?.appendingPathComponent("\(name).pptx")
        ].compactMap { $0 }

        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            if var deck = try? PPTXImporter.importDeck(from: url) {
                deck.title = title
                return deck
            }
        }
        return FoliosDeck(version: 1, title: title, slides: [FoliosDeck.layout("title")])
    }

    // MARK: - Starters

    private static func startupPitch() -> FoliosDeck {
        FoliosDeck(version: 1, title: "Startup Outline", slides: [
            .blank(background: "#0f172a", elements: [
                .make(.text, x: 80, y: 220, w: 1120, h: 100) {
                    $0.text = "Your Company"; $0.size = 72; $0.bold = true; $0.color = "#ffffff"; $0.align = .center
                },
                .make(.text, x: 160, y: 340, w: 960, h: 60) {
                    $0.text = "One-line value proposition goes here."; $0.size = 28; $0.color = "#94a3b8"; $0.align = .center
                }
            ]),
            FoliosDeck.layout("body"),
            FoliosDeck.layout("two"),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Traction"; $0.size = 48; $0.bold = true; $0.color = "#0f172a"
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 400) {
                    $0.text = "• Metric 1\n• Metric 2\n• Metric 3"; $0.size = 32; $0.leading = 1.4
                }
            ]),
            .blank(background: "#0f172a", elements: [
                .make(.text, x: 80, y: 280, w: 1120, h: 80) {
                    $0.text = "The Ask"; $0.size = 56; $0.bold = true; $0.color = "#ffffff"; $0.align = .center
                }
            ])
        ])
    }

    private static func teamMeeting() -> FoliosDeck {
        FoliosDeck(version: 1, title: "Team Meeting", slides: [
            .blank(background: "#ffffff", elements: [
                .make(.rect, x: 0, y: 0, w: 1280, h: 12) { $0.fill = "#e37400" },
                .make(.text, x: 72, y: 80, w: 1100, h: 80) {
                    $0.text = "Weekly Team Sync"; $0.size = 56; $0.bold = true; $0.color = "#202124"
                },
                .make(.text, x: 72, y: 200, w: 1100, h: 300) {
                    $0.text = "1. Wins\n2. Priorities\n3. Blockers\n4. Decisions"; $0.size = 30; $0.leading = 1.4
                }
            ]),
            FoliosDeck.layout("body")
        ])
    }
}
