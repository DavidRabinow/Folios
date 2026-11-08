import Foundation

/// Free editable starter decks (local, no network).
enum DemoDecks {
    struct Template: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let accent: String
        let make: () -> FoliosDeck
    }

    static let all: [Template] = [
        Template(id: "blank", title: "Blank", subtitle: "16:9 clean start", accent: "#1a73e8", make: {
            FoliosDeck(version: 1, title: "Untitled presentation", slides: [FoliosDeck.layout("title")])
        }),
        Template(id: "field", title: "Field Notes", subtitle: "Sample photo essay", accent: "#183f34", make: SampleDeck.fieldNotes),
        Template(id: "pitch", title: "Startup Pitch", subtitle: "5-slide pitch outline", accent: "#0b8043", make: startupPitch),
        Template(id: "meeting", title: "Team Meeting", subtitle: "Agenda + notes", accent: "#e37400", make: teamMeeting),
        Template(id: "marketing", title: "Product Launch", subtitle: "Marketing storyboard", accent: "#a142f4", make: productLaunch),
        Template(id: "classroom", title: "Lesson Plan", subtitle: "Teach & discuss", accent: "#1a73e8", make: lessonPlan)
    ]

    // MARK: - Startup Pitch

    private static func startupPitch() -> FoliosDeck {
        FoliosDeck(version: 1, title: "Startup Pitch", slides: [
            .blank(background: "#0f172a", elements: [
                .make(.text, x: 80, y: 220, w: 1120, h: 100) {
                    $0.text = "Your Company"; $0.size = 72; $0.bold = true; $0.color = "#ffffff"; $0.align = .center
                },
                .make(.text, x: 160, y: 340, w: 960, h: 60) {
                    $0.text = "One-line value proposition goes here."; $0.size = 28; $0.color = "#94a3b8"; $0.align = .center
                },
                .make(.text, x: 80, y: 620, w: 1120, h: 40) {
                    $0.text = "Founder Name  ·  2026"; $0.size = 18; $0.color = "#64748b"; $0.align = .center
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "The Problem"; $0.size = 48; $0.bold = true; $0.color = "#0f172a"
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 400) {
                    $0.text = "• Who hurts today?\n• How big is the pain?\n• Why existing options fail?\n• What happens if nothing changes?"; $0.size = 32; $0.color = "#334155"; $0.list = .none; $0.leading = 1.45
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Our Solution"; $0.size = 48; $0.bold = true; $0.color = "#0f172a"
                },
                .make(.rect, x: 72, y: 170, w: 360, h: 420) { $0.fill = "#ecfdf5" },
                .make(.rect, x: 460, y: 170, w: 360, h: 420) { $0.fill = "#eff6ff" },
                .make(.rect, x: 848, y: 170, w: 360, h: 420) { $0.fill = "#fef3c7" },
                .make(.text, x: 92, y: 200, w: 320, h: 80) { $0.text = "Product"; $0.size = 28; $0.bold = true; $0.color = "#065f46" },
                .make(.text, x: 92, y: 280, w: 320, h: 240) { $0.text = "Describe what you built in 2–3 sentences."; $0.size = 22; $0.color = "#064e3b" },
                .make(.text, x: 480, y: 200, w: 320, h: 80) { $0.text = "How it works"; $0.size = 28; $0.bold = true; $0.color = "#1e40af" },
                .make(.text, x: 480, y: 280, w: 320, h: 240) { $0.text = "Simple flow: step 1 → step 2 → outcome."; $0.size = 22; $0.color = "#1e3a8a" },
                .make(.text, x: 868, y: 200, w: 320, h: 80) { $0.text = "Why now"; $0.size = 28; $0.bold = true; $0.color = "#92400e" },
                .make(.text, x: 868, y: 280, w: 320, h: 240) { $0.text = "Timing, tech, or market shift that unlocks this."; $0.size = 22; $0.color = "#78350f" }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Market & Traction"; $0.size = 48; $0.bold = true; $0.color = "#0f172a"
                },
                .make(.text, x: 100, y: 220, w: 340, h: 100) {
                    $0.text = "$TAM"; $0.size = 64; $0.bold = true; $0.color = "#0b8043"; $0.align = .center
                },
                .make(.text, x: 100, y: 330, w: 340, h: 50) {
                    $0.text = "Total market"; $0.size = 22; $0.color = "#64748b"; $0.align = .center
                },
                .make(.text, x: 470, y: 220, w: 340, h: 100) {
                    $0.text = "$ARR"; $0.size = 64; $0.bold = true; $0.color = "#1a73e8"; $0.align = .center
                },
                .make(.text, x: 470, y: 330, w: 340, h: 50) {
                    $0.text = "Revenue / pilots"; $0.size = 22; $0.color = "#64748b"; $0.align = .center
                },
                .make(.text, x: 840, y: 220, w: 340, h: 100) {
                    $0.text = "N users"; $0.size = 64; $0.bold = true; $0.color = "#e37400"; $0.align = .center
                },
                .make(.text, x: 840, y: 330, w: 340, h: 50) {
                    $0.text = "Customers"; $0.size = 22; $0.color = "#64748b"; $0.align = .center
                }
            ]),
            .blank(background: "#0f172a", elements: [
                .make(.text, x: 80, y: 240, w: 1120, h: 80) {
                    $0.text = "The Ask"; $0.size = 56; $0.bold = true; $0.color = "#ffffff"; $0.align = .center
                },
                .make(.text, x: 160, y: 340, w: 960, h: 120) {
                    $0.text = "Raising $X to hire Y and ship Z.\nReplace with your round details."; $0.size = 28; $0.color = "#94a3b8"; $0.align = .center
                }
            ])
        ])
    }

    // MARK: - Team Meeting

    private static func teamMeeting() -> FoliosDeck {
        FoliosDeck(version: 1, title: "Team Meeting", slides: [
            .blank(background: "#ffffff", elements: [
                .make(.rect, x: 0, y: 0, w: 1280, h: 12) { $0.fill = "#e37400" },
                .make(.text, x: 72, y: 80, w: 1100, h: 80) {
                    $0.text = "Weekly Team Sync"; $0.size = 56; $0.bold = true; $0.color = "#202124"
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 50) {
                    $0.text = "Date · Room / Zoom · 30 minutes"; $0.size = 24; $0.color = "#5f6368"
                },
                .make(.text, x: 72, y: 300, w: 1100, h: 300) {
                    $0.text = "1. Wins (5 min)\n2. Priorities (10 min)\n3. Blockers (10 min)\n4. Decisions & owners (5 min)"; $0.size = 30; $0.color = "#202124"; $0.leading = 1.4
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Wins since last week"; $0.size = 44; $0.bold = true
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 420) {
                    $0.text = "• \n• \n• "; $0.size = 32; $0.list = .bullet; $0.leading = 1.5
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Priorities this week"; $0.size = 44; $0.bold = true
                },
                .make(.text, x: 72, y: 180, w: 530, h: 420) {
                    $0.text = "Owner A\n• Task\n• Task"; $0.size = 28; $0.leading = 1.35
                },
                .make(.text, x: 660, y: 180, w: 530, h: 420) {
                    $0.text = "Owner B\n• Task\n• Task"; $0.size = 28; $0.leading = 1.35
                }
            ]),
            .blank(background: "#fff8f0", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Decisions & owners"; $0.size = 44; $0.bold = true; $0.color = "#e37400"
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 420) {
                    $0.text = "Decision → Owner → Due date\n\n1.\n2.\n3."; $0.size = 28; $0.leading = 1.4
                }
            ])
        ])
    }

    // MARK: - Product Launch

    private static func productLaunch() -> FoliosDeck {
        FoliosDeck(version: 1, title: "Product Launch", slides: [
            .blank(background: "#1a0b2e", elements: [
                .make(.text, x: 80, y: 250, w: 1120, h: 90) {
                    $0.text = "Launch Day"; $0.size = 72; $0.bold = true; $0.color = "#ffffff"; $0.align = .center
                },
                .make(.text, x: 160, y: 360, w: 960, h: 60) {
                    $0.text = "Product name — tagline"; $0.size = 30; $0.color = "#d8b4fe"; $0.align = .center
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Who it's for"; $0.size = 48; $0.bold = true
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 400) {
                    $0.text = "Primary audience:\n\nJob to be done:\n\nObjections we must crush:"; $0.size = 30; $0.leading = 1.4
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Channel plan"; $0.size = 48; $0.bold = true
                },
                .make(.rect, x: 72, y: 170, w: 360, h: 420) { $0.fill = "#f3e8ff" },
                .make(.rect, x: 460, y: 170, w: 360, h: 420) { $0.fill = "#ede9fe" },
                .make(.rect, x: 848, y: 170, w: 360, h: 420) { $0.fill = "#e0e7ff" },
                .make(.text, x: 92, y: 210, w: 320, h: 60) { $0.text = "Owned"; $0.size = 28; $0.bold = true; $0.color = "#6b21a8" },
                .make(.text, x: 92, y: 280, w: 320, h: 260) { $0.text = "Email\nBlog\nIn-app"; $0.size = 24; $0.color = "#581c87"; $0.leading = 1.5 },
                .make(.text, x: 480, y: 210, w: 320, h: 60) { $0.text = "Earned"; $0.size = 28; $0.bold = true; $0.color = "#5b21b6" },
                .make(.text, x: 480, y: 280, w: 320, h: 260) { $0.text = "PR\nPartners\nCommunity"; $0.size = 24; $0.color = "#4c1d95"; $0.leading = 1.5 },
                .make(.text, x: 868, y: 210, w: 320, h: 60) { $0.text = "Paid"; $0.size = 28; $0.bold = true; $0.color = "#3730a3" },
                .make(.text, x: 868, y: 280, w: 320, h: 260) { $0.text = "Ads\nSponsors\nInfluencers"; $0.size = 24; $0.color = "#312e81"; $0.leading = 1.5 }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Launch checklist"; $0.size = 48; $0.bold = true
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 420) {
                    $0.text = "☐ Landing page live\n☐ Pricing confirmed\n☐ Support docs ready\n☐ Social posts queued\n☐ Metrics dashboard"; $0.size = 30; $0.leading = 1.45
                }
            ])
        ])
    }

    // MARK: - Lesson Plan

    private static func lessonPlan() -> FoliosDeck {
        FoliosDeck(version: 1, title: "Lesson Plan", slides: [
            .blank(background: "#e8f0fe", elements: [
                .make(.text, x: 80, y: 220, w: 1120, h: 90) {
                    $0.text = "Today's Lesson"; $0.size = 64; $0.bold = true; $0.color = "#174ea6"; $0.align = .center
                },
                .make(.text, x: 160, y: 340, w: 960, h: 60) {
                    $0.text = "Topic · Grade / Course · Duration"; $0.size = 26; $0.color = "#1a73e8"; $0.align = .center
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Learning goals"; $0.size = 48; $0.bold = true; $0.color = "#174ea6"
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 420) {
                    $0.text = "By the end of class, students can:\n\n1.\n2.\n3."; $0.size = 30; $0.leading = 1.4
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Warm-up (5 min)"; $0.size = 44; $0.bold = true
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 400) {
                    $0.text = "Prompt / question for the room:\n\n"; $0.size = 30
                }
            ]),
            .blank(background: "#ffffff", elements: [
                .make(.text, x: 72, y: 60, w: 1100, h: 70) {
                    $0.text = "Discussion"; $0.size = 48; $0.bold = true
                },
                .make(.text, x: 72, y: 180, w: 1100, h: 400) {
                    $0.text = "Key idea 1\n\nKey idea 2\n\nKey idea 3"; $0.size = 32; $0.leading = 1.5
                }
            ]),
            .blank(background: "#e8f0fe", elements: [
                .make(.text, x: 80, y: 240, w: 1120, h: 80) {
                    $0.text = "Exit ticket"; $0.size = 56; $0.bold = true; $0.color = "#174ea6"; $0.align = .center
                },
                .make(.text, x: 160, y: 360, w: 960, h: 80) {
                    $0.text = "One sentence: what did you learn?"; $0.size = 28; $0.color = "#1a73e8"; $0.align = .center
                }
            ])
        ])
    }
}
