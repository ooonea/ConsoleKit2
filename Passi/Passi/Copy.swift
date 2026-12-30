import Foundation

enum Copy {
    private static var italian: Bool {
        Locale.current.language.languageCode?.identifier == "it"
    }

    static func text(_ italianText: String, _ english: String) -> String {
        italian ? italianText : english
    }

    static var today: String { text("oggi", "today") }
    static var steps: String { text("passi", "steps") }
    static var stepsToday: String { text("passi oggi", "steps today") }
    static func ofGoal(_ goal: String) -> String { text("di \(goal)", "of \(goal)") }
    static var distance: String { text("distanza", "distance") }
    static var floors: String { text("piani", "floors") }
    static var week: String { text("settimana", "week") }
    static var goal: String { text("obiettivo", "goal") }
    static var goalTitle: String { text("Obiettivo giornaliero", "Daily goal") }
    static var goalHint: String { text("Tocca per cambiare", "Tap to change") }
    static var save: String { text("Salva", "Save") }
    static var cancel: String { text("Annulla", "Cancel") }
    static var allowTitle: String { text("I tuoi passi,\nin un colpo d’occhio.", "Your steps,\nat a glance.") }
    static var allowBody: String {
        text(
            "Passi legge il movimento dell’iPhone e, se vuoi, i dati di Salute. Così il totale resta giusto anche con l’Apple Watch.",
            "Passi reads iPhone motion and, if you allow it, Health data, so the total stays right even with Apple Watch."
        )
    }
    static var allowAction: String { text("Consenti accesso", "Allow access") }
    static var deniedTitle: String { text("Accesso spento", "Access is off") }
    static var deniedBody: String {
        text(
            "Senza Movimento o Salute non posso contare i passi. Puoi riattivarli da Impostazioni.",
            "Without Motion or Health I cannot count steps. You can turn them back on in Settings."
        )
    }
    static var openSettings: String { text("Apri Impostazioni", "Open Settings") }
    static var unavailableTitle: String { text("Sensore non disponibile", "Sensor unavailable") }
    static var unavailableBody: String {
        text(
            "Questo dispositivo non fornisce i passi. Apri Passi su un iPhone.",
            "This device does not provide step data. Open Passi on an iPhone."
        )
    }
    static var retry: String { text("Riprova", "Try again") }
    static var goalReached: String { text("Obiettivo raggiunto", "Goal reached") }
    static var remaining: String { text("mancano", "to go") }
    static func stepsAccessibility(_ steps: String, _ goal: String) -> String {
        text("\(steps) passi oggi, obiettivo \(goal)", "\(steps) steps today, goal \(goal)")
    }
}
