import Foundation

/// How Yumi answers a hug (the Câlin drawer). It depends on the hug and on how he feels: the
/// same tickles make him laugh when all is well, fight a smile when he sulks, yawn when he is
/// tired and ask for gentleness when he is unwell. Every hug of the catalog has its own lines;
/// an unknown id gets the fallback.
enum PhoneHugReactions {
    struct Reaction: Equatable {
        var pose: YumiPose
        var emote: BotEmote
        var mood: YumiMood?
        /// A sound of Resources/sounds, without its extension.
        var sound: String
        var line: String
    }

    /// How he feels, in the order it wins: unwell first, then sulking, then tired.
    enum Feeling: CaseIterable {
        case happy, sulking, tired, unwell

        init(_ needs: Needs) {
            if needs.health < 50 { self = .unwell }
            else if needs.isSulking { self = .sulking }
            else if needs.sleep < 30 { self = .tired }
            else { self = .happy }
        }
    }

    static func reaction(to hug: Hug, needs: Needs, asleep: Bool) -> Reaction {
        if asleep { return Reaction(pose: .stretch, emote: .yawn, mood: .asleep, sound: "yawn", line: loc("Mmh… zzz… encore…")) }
        var reaction = reaction(to: hug.id, feeling: Feeling(needs))
        reaction.sound = sound(for: hug.id, feeling: Feeling(needs))
        return reaction
    }

    /// The sound of a gesture: a giggle for tickles, a « mouah » for kisses, a clap for a high
    /// five, a « wiii » when he flies; grumbled when he sulks, yawned when he is tired.
    static func sound(for id: String, feeling: Feeling) -> String {
        switch feeling {
        case .sulking: return "hug-grumpy"
        case .tired: return "yawn"
        case .unwell: return "bandage"
        case .happy: break
        }
        switch id {
        case "chatouilles", "chatouilles-pieds", "souffler-ventre", "plume", "pichenette": return "giggle"
        case "bisou", "bisou-esquimau", "bisou-front", "bisou-papillon": return "kiss"
        case "check", "high-five", "check-coude", "applaudir", "tape-dos": return "clap"
        case "porter", "faire-tourner", "danse", "balancoire": return "spin"
        case "berceuse": return "lullaby"
        default: return "hug"
        }
    }

    static func reaction(to id: String, feeling: Feeling) -> Reaction {
        let set = lines(for: id)
        return switch feeling {
        case .happy: set.happy
        case .sulking: set.sulking
        case .tired: set.tired
        case .unwell: set.unwell
        }
    }

    private struct Set4 {
        var happy, sulking, tired, unwell: Reaction
    }

    private static func r(_ pose: YumiPose, _ emote: BotEmote, _ mood: YumiMood?, _ sound: String, _ line: String) -> Reaction {
        Reaction(pose: pose, emote: emote, mood: mood, sound: sound, line: line)
    }

    private static func lines(for id: String) -> Set4 {
        switch id {
        case "chatouilles": Set4(
            happy: r(.shake, .happy, .happy, "pop", loc("Hihi ! Arrête… Non, continue !")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Je ne rigolerai pas. Hi… Non ! Je boude.")),
            tired: r(.stretch, .yawn, .neutral, "yawn", loc("Hihi… haaa… Trop fatigué pour rire.")),
            unwell: r(.dip, .happy, .worried, "blip", loc("Doucement… Rire, ça me fait tousser.")))
        case "bisou": Set4(
            happy: r(.pop, .love, .happy, "love", loc("Smack ! Moi aussi.")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Un bisou ne suffira pas. Bon… peut-être deux.")),
            tired: r(.dip, .love, .neutral, "yawn", loc("Smack… Un bisou tout endormi, ça compte aussi.")),
            unwell: r(.dip, .love, .worried, "love", loc("Un bisou magique ? Ça va déjà un peu mieux.")))
        case "check": Set4(
            happy: r(.boing, .proud, .happy, "proud", loc("Check ! Trop stylé.")),
            sulking: r(.squash, .annoyed, .annoyed, "slap", loc("Check tout mou. Je n'ai pas encore pardonné.")),
            tired: r(.dip, .yawn, .neutral, "tick", loc("Check au ralenti… Pouf.")),
            unwell: r(.pop, .proud, .worried, "blip", loc("Un petit check tout doux. Je garde mes forces.")))
        case "gratter": Set4(
            happy: r(.stretch, .wink, .happy, "wink", loc("Oh oui, juste là…")),
            sulking: r(.shake, .annoyed, .annoyed, "annoyed", loc("Pas la tête, je boude. Un peu à gauche quand même.")),
            tired: r(.stretch, .yawn, .neutral, "yawn", loc("Continue… je vais m'endormir comme ça.")),
            unwell: r(.dip, .wink, .worried, "blip", loc("Ça calme ma tête qui tourne. Merci.")))
        case "porter": Set4(
            happy: r(.jump, .happy, .happy, "pop", loc("Je vole ! Repose-moi doucement, hein.")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Repose-moi ! … Bon, encore cinq secondes.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Porte-moi jusqu'au lit, tant que tu y es.")),
            unwell: r(.dip, .love, .worried, "blip", loc("Tout doux… J'ai le ventre qui fait des vagues.")))
        case "calin-doux": Set4(
            happy: r(.squash, .love, .happy, "love", loc("Tout doux… J'aime bien.")),
            sulking: r(.squash, .love, .annoyed, "annoyed", loc("Je fonds un peu. Juste un peu, hein !")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Mmh… On fait une sieste comme ça ?")),
            unwell: r(.dip, .love, .worried, "love", loc("C'est le meilleur des médicaments.")))
        case "bisou-esquimau": Set4(
            happy: r(.dip, .love, .happy, "love", loc("Nez contre nez !")),
            sulking: r(.shake, .annoyed, .annoyed, "annoyed", loc("Mon nez boude aussi. Il a le droit.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Nez contre nez… et dodo contre dodo.")),
            unwell: r(.dip, .love, .worried, "blip", loc("Attention, mon nez coule un peu…")))
        case "high-five": Set4(
            happy: r(.wave, .proud, .happy, "slap", loc("Tape-m'en cinq ! Ouille… Encore !")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Je ne lève pas la main. Bon, un doigt.")),
            tired: r(.dip, .yawn, .neutral, "tick", loc("Tape-m'en… deux. Je n'ai plus de force.")),
            unwell: r(.pop, .proud, .worried, "blip", loc("Un cinq tout léger, sinon tout tourne.")))
        case "faire-tourner": Set4(
            happy: r(.shake, .surprised, .surprised, "dizzy", loc("Wouhouuu ! La tête me tourne…")),
            sulking: r(.shake, .annoyed, .annoyed, "dizzy", loc("Je boude en tournant. C'est encore plus fort.")),
            tired: r(.shake, .yawn, .surprised, "dizzy", loc("Ça tourne, ça tourne… Je vois des moutons.")),
            unwell: r(.dip, .surprised, .worried, "dizzy", loc("Stop ! Mon ventre n'est pas d'accord.")))
        case "calin-geant": Set4(
            happy: r(.celebrate, .love, .happy, "love", loc("LE câlin géant ! Mon préféré.")),
            sulking: r(.celebrate, .love, .wink, "love", loc("Bon. Là, je ne peux plus bouder. C'est de la triche.")),
            tired: r(.squash, .yawn, .happy, "yawn", loc("Un câlin géant, une couette géante. Parfait.")),
            unwell: r(.squash, .love, .worried, "love", loc("Serre fort… Ça fait fuir les microbes.")))
        case "pichenette": Set4(
            happy: r(.boing, .surprised, .surprised, "tick", loc("Tic ! Hé, ça chatouille le front.")),
            sulking: r(.shake, .annoyed, .annoyed, "slap", loc("Une pichenette ? Je note ça dans mon carnet.")),
            tired: r(.dip, .yawn, .neutral, "tick", loc("Je suis réveillé ! … Presque.")),
            unwell: r(.dip, .annoyed, .worried, "blip", loc("Aïe, pas aujourd'hui… Je suis tout fragile.")))
        case "tape-dos": Set4(
            happy: r(.boing, .proud, .happy, "proud", loc("Merci, coach ! Je me sens capable de tout.")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Pas de tape. Mon dos boude aussi.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Doucement, je vais tomber… de sommeil.")),
            unwell: r(.shake, .surprised, .worried, "blip", loc("Kof kof ! Ah, ça débouche.")))
        case "coiffer": Set4(
            happy: r(.stretch, .wink, .wink, "wink", loc("Une mèche par ici… Trop beau, non ?")),
            sulking: r(.shake, .annoyed, .annoyed, "annoyed", loc("Je me décoiffe exprès. Voilà.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Coiffe-moi pour dormir, c'est important.")),
            unwell: r(.dip, .wink, .worried, "blip", loc("Au moins, je serai bien coiffé pour être malade.")))
        case "applaudir": Set4(
            happy: r(.celebrate, .proud, .happy, "proud", loc("Merci, merci ! Je signe des autographes.")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Applaudir ne marchera pas. Continue quand même.")),
            tired: r(.stretch, .yawn, .neutral, "yawn", loc("Moins fort… Mes oreilles dorment déjà.")),
            unwell: r(.pop, .proud, .worried, "blip", loc("Je salue depuis mon lit. Bravo, moi !")))
        case "bisou-front": Set4(
            happy: r(.pop, .love, .happy, "love", loc("Pile au milieu. Tu vises bien !")),
            sulking: r(.squash, .love, .annoyed, "annoyed", loc("Le front, c'est déloyal. Ça marche trop bien.")),
            tired: r(.dip, .love, .neutral, "yawn", loc("Un bisou de bonne nuit ? Déjà ?")),
            unwell: r(.dip, .love, .worried, "love", loc("Tu prends ma température ? J'ai un peu chaud.")))
        case "check-coude": Set4(
            happy: r(.boing, .wink, .wink, "pop", loc("Coude contre coude. La classe absolue.")),
            sulking: r(.shake, .annoyed, .annoyed, "annoyed", loc("Mon coude ne te parle pas.")),
            tired: r(.dip, .yawn, .neutral, "tick", loc("Check du coude… sans ouvrir les yeux.")),
            unwell: r(.pop, .wink, .worried, "blip", loc("Le coude, c'est malin : pas de microbes.")))
        case "berceuse": Set4(
            happy: r(.wave, .love, .happy, "love", loc("Joli ! Mais je ne suis pas fatigué. Pas du tout.")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Je boude en musique. C'est plus classe.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Encore un couplet… et… zzz…")),
            unwell: r(.dip, .love, .worried, "love", loc("Chante encore. Ça soigne mieux que le sirop.")))
        case "souffler-ventre": Set4(
            happy: r(.shake, .happy, .happy, "pop", loc("Prrrt ! Hahaha ! On dirait un prout !")),
            sulking: r(.shake, .annoyed, .annoyed, "annoyed", loc("Pas le ventre ! Hihi… Non. Je boude. Hihi.")),
            tired: r(.squash, .yawn, .happy, "yawn", loc("Prrrt… Même mon ventre rigole en dormant.")),
            unwell: r(.dip, .annoyed, .worried, "blip", loc("Pas le ventre, il gargouille déjà assez.")))
        case "chatouilles-pieds": Set4(
            happy: r(.shake, .happy, .happy, "pop", loc("Pas les pieds ! Si, les pieds ! Hihihi !")),
            sulking: r(.shake, .annoyed, .annoyed, "annoyed", loc("Mes pieds ne sont pas chatouilleux. Hi. Pas du tout.")),
            tired: r(.stretch, .yawn, .neutral, "yawn", loc("Mes pieds dorment déjà. Ils ne sentent ri… hihi !")),
            unwell: r(.dip, .happy, .worried, "blip", loc("Hihi… Doucement, j'ai les pieds tout froids.")))
        case "massage": Set4(
            happy: r(.stretch, .wink, .wink, "wink", loc("Ahhh… Tu as des mains en or.")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Je suis toujours fâché… Oh, là, oui… Fâché, je disais.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Massage plus fatigue égale ronflement.")),
            unwell: r(.dip, .love, .worried, "love", loc("Ça détend tout. Même les microbes se reposent.")))
        case "danse": Set4(
            happy: r(.celebrate, .happy, .happy, "finish", loc("On danse ! Regarde mon pas spécial !")),
            sulking: r(.boing, .annoyed, .annoyed, "annoyed", loc("Je ne danse pas. C'est mon pied qui bouge tout seul.")),
            tired: r(.squash, .yawn, .neutral, "yawn", loc("Un slow, alors. Tout, tout lent.")),
            unwell: r(.dip, .happy, .worried, "blip", loc("Je danse avec les yeux. C'est tout ce que je peux.")))
        case "plume": Set4(
            happy: r(.shake, .happy, .happy, "pop", loc("Une plume ! Ah… ah… ATCHOUM ! Hihi.")),
            sulking: r(.shake, .annoyed, .annoyed, "annoyed", loc("Range cette plume. Hihi. Range-la, j'ai dit !")),
            tired: r(.stretch, .yawn, .neutral, "yawn", loc("Une plume, douce comme un oreiller…")),
            unwell: r(.shake, .surprised, .worried, "dizzy", loc("Atchoum ! Pas la plume, j'ai le nez tout fragile.")))
        case "calin-groupe": Set4(
            happy: r(.celebrate, .love, .happy, "love", loc("Tout le monde dans le câlin ! Même toi, le coussin.")),
            sulking: r(.squash, .love, .wink, "love", loc("Aucune bouderie ne résiste à un câlin de groupe.")),
            tired: r(.squash, .yawn, .happy, "yawn", loc("On reste comme ça, tous ensemble, et on dort.")),
            unwell: r(.dip, .love, .worried, "love", loc("Tout ce monde pour moi ? Je guéris déjà.")))
        case "bisou-papillon": Set4(
            happy: r(.pop, .love, .wink, "wink", loc("Des cils qui chatouillent… C'est un bisou de luxe.")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Je ferme les yeux pour ne pas te voir. Oups, ça fait un bisou.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Mes paupières sont déjà lourdes… Bonne nuit, papillon.")),
            unwell: r(.dip, .love, .worried, "love", loc("Léger comme un papillon. Parfait pour aujourd'hui.")))
        case "balancoire": Set4(
            happy: r(.jump, .happy, .happy, "pop", loc("Plus haut ! Plus haut ! Je touche les nuages !")),
            sulking: r(.boing, .annoyed, .annoyed, "annoyed", loc("Je boude… mais plus haut, s'il te plaît.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Doucement… comme un bateau… zzz.")),
            unwell: r(.dip, .surprised, .worried, "dizzy", loc("Pas trop haut, mon ventre a le mal de mer.")))
        default: Set4(
            happy: r(.jump, .happy, .happy, "love", loc("Merci !")),
            sulking: r(.squash, .annoyed, .annoyed, "annoyed", loc("Hmpf… Bon, d'accord. Encore un.")),
            tired: r(.dip, .yawn, .neutral, "yawn", loc("Merci… Je bâille, mais j'ai aimé.")),
            unwell: r(.dip, .love, .worried, "blip", loc("Merci, ça me fait du bien.")))
        }
    }
}
