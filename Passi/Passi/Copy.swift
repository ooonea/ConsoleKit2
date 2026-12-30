import Foundation

/// Testi dell'interfaccia. Le traduzioni sono in `Localizable.xcstrings`.
enum Copy {
    static var steps: String { String(localized: "steps", defaultValue: "passi") }
    static var stepsToday: String { String(localized: "stepsToday", defaultValue: "passi oggi") }
    static func ofGoal(_ goal: String) -> String {
        String(localized: "ofGoal \(goal)", defaultValue: "di \(goal)")
    }
    static var distance: String { String(localized: "distance", defaultValue: "distanza") }
    static var floors: String { String(localized: "floors", defaultValue: "piani") }
    static var week: String { String(localized: "week", defaultValue: "settimana") }
    static var goalTitle: String { String(localized: "goalTitle", defaultValue: "Obiettivo") }
    static var goalHint: String { String(localized: "goalHint", defaultValue: "Tocca per cambiare") }
    static var save: String { String(localized: "save", defaultValue: "Salva") }
    static var cancel: String { String(localized: "cancel", defaultValue: "Annulla") }
    static var done: String { String(localized: "done", defaultValue: "Fine") }
    static var allowTitle: String { String(localized: "allowTitle", defaultValue: "I tuoi passi,\nin un colpo d’occhio.") }
    static var allowBody: String {
        String(localized: "allowBody", defaultValue: "Passi usa il sensore di movimento dell’iPhone per contare i passi di oggi. I dati restano sul telefono.")
    }
    static var allowAction: String { String(localized: "allowAction", defaultValue: "Consenti accesso") }
    static var deniedTitle: String { String(localized: "deniedTitle", defaultValue: "Accesso spento") }
    static var deniedBody: String {
        String(localized: "deniedBody", defaultValue: "Senza accesso a Movimento non posso contare i passi. Puoi riattivarlo da Impostazioni.")
    }
    static var openSettings: String { String(localized: "openSettings", defaultValue: "Apri Impostazioni") }
    static var unavailableTitle: String { String(localized: "unavailableTitle", defaultValue: "Sensore non disponibile") }
    static var unavailableBody: String {
        String(localized: "unavailableBody", defaultValue: "Questo dispositivo non fornisce i passi. Apri Passi su un iPhone.")
    }
    static var retry: String { String(localized: "retry", defaultValue: "Riprova") }
    static var goalReached: String { String(localized: "goalReached", defaultValue: "Obiettivo raggiunto") }
    static func remaining(_ steps: String) -> String {
        String(localized: "remaining \(steps)", defaultValue: "mancano \(steps)")
    }
    static func stepsAccessibility(_ steps: String, _ goal: String) -> String {
        String(localized: "stepsAccessibility \(steps) \(goal)", defaultValue: "\(steps) passi oggi, obiettivo \(goal)")
    }
    static var achievements: String { String(localized: "achievements", defaultValue: "Riconoscimenti") }
    static func unlockedCount(_ unlocked: Int, _ total: Int) -> String {
        String(localized: "unlockedCount \(unlocked) \(total)", defaultValue: "\(unlocked) di \(total) sbloccati")
    }
    static func achievementTitle(_ id: AchievementID) -> String {
        switch id {
        case .firstSteps: String(localized: "achievement.firstSteps.title", defaultValue: "Primi passi")
        case .fiveThousand: String(localized: "achievement.fiveThousand.title", defaultValue: "Buon passo")
        case .tenThousand: String(localized: "achievement.tenThousand.title", defaultValue: "Diecimila")
        case .twentyThousand: String(localized: "achievement.twentyThousand.title", defaultValue: "Ventimila")
        case .streak3: String(localized: "achievement.streak3.title", defaultValue: "Tre di fila")
        case .streak7: String(localized: "achievement.streak7.title", defaultValue: "Settimana piena")
        case .fiftyKWeek: String(localized: "achievement.fiftyKWeek.title", defaultValue: "Cinquantamila")
        case .hundredKTotal: String(localized: "achievement.hundredKTotal.title", defaultValue: "Centomila")
        }
    }
    static func achievementDetail(_ id: AchievementID) -> String {
        switch id {
        case .firstSteps: String(localized: "achievement.firstSteps.detail", defaultValue: "Registra i primi passi della giornata")
        case .fiveThousand: String(localized: "achievement.fiveThousand.detail", defaultValue: "Fai 5.000 passi in un giorno")
        case .tenThousand: String(localized: "achievement.tenThousand.detail", defaultValue: "Fai 10.000 passi in un giorno")
        case .twentyThousand: String(localized: "achievement.twentyThousand.detail", defaultValue: "Fai 20.000 passi in un giorno")
        case .streak3: String(localized: "achievement.streak3.detail", defaultValue: "Raggiungi l’obiettivo per 3 giorni di fila")
        case .streak7: String(localized: "achievement.streak7.detail", defaultValue: "Raggiungi l’obiettivo per 7 giorni di fila")
        case .fiftyKWeek: String(localized: "achievement.fiftyKWeek.detail", defaultValue: "Fai 50.000 passi in 7 giorni")
        case .hundredKTotal: String(localized: "achievement.hundredKTotal.detail", defaultValue: "Raggiungi 100.000 passi da quando usi Passi")
        }
    }
}
