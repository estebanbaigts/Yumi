import Foundation

/// How Yumi goes to bed.
enum PhoneSleepMode: String, CaseIterable, Identifiable {
    case lullaby, story, nightLight
    var id: String { rawValue }

    var emoji: String {
        switch self {
        case .lullaby: "🎶"
        case .story: "📖"
        case .nightLight: "🕯️"
        }
    }

    var title: String {
        switch self {
        case .lullaby: loc("Berceuse")
        case .story: loc("Histoire")
        case .nightLight: loc("Veilleuse")
        }
    }

    var detail: String {
        switch self {
        case .lullaby: loc("Il fredonne et s'endort")
        case .story: loc("Il raconte une petite histoire")
        case .nightLight: loc("Une lumière douce toute la nuit")
        }
    }
}

/// What he says at bedtime: lullabies he hums and tiny stories he tells. All written for Yumi.
enum PhoneBedtime {
    /// Three lines of a lullaby, one of several.
    static func lullaby() -> [String] {
        let all: [[String]] = [
            [loc("♪ La lune se lève, tout doux, tout doux…"), loc("♪ Les étoiles clignent, elles font dodo…"), loc("♪ Et moi aussi… Zzz…")],
            [loc("♪ Ferme les yeux, petit nuage…"), loc("♪ Le vent te berce, il est très sage…"), loc("♪ Bonne nuit… Zzz…")],
            [loc("♪ Une fraise, deux fraises, trois fraises…"), loc("♪ Je les compte et mes yeux se taisent…"), loc("♪ Quatre fraises… Zzz…")],
            [loc("♪ Doucement la nuit arrive…"), loc("♪ Elle me borde, elle me couvre…"), loc("♪ À demain… Zzz…")],
        ]
        return all.randomElement() ?? all[0]
    }

    /// A story in three bubbles, one of several.
    static func story() -> [String] {
        let all: [[String]] = [
            [loc("Il était une fois une étoile qui voulait goûter un nuage."),
             loc("Elle descendit tout doucement, et le nuage avait un goût de barbe à papa."),
             loc("Depuis, elle revient chaque nuit pour un petit dessert.")],
            [loc("Un petit escargot rêvait de faire le tour du jardin."),
             loc("Ça lui prit trois jours, deux siestes et beaucoup de courage."),
             loc("Au bout, il trouva une fraise rien que pour lui.")],
            [loc("Une loutre avait perdu son caillou préféré."),
             loc("Toutes ses amies plongèrent pour l'aider à le chercher."),
             loc("Elles le trouvèrent, et s'endormirent en se tenant la patte.")],
            [loc("La lune avait le hoquet, et ça faisait trembler la mer."),
             loc("Un petit poisson lui fit très peur en criant « Bouh ! »."),
             loc("Le hoquet s'arrêta, et la mer redevint toute calme.")],
            [loc("Il était une fois un petit Yumi qui ne voulait pas dormir."),
             loc("Il compta les moutons, puis les fraises, puis les étoiles."),
             loc("Il en était à mille quand il ferma les yeux.")],
        ]
        return all.randomElement() ?? all[0]
    }
}
