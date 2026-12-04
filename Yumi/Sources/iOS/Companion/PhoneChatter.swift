import Foundation

/// What Yumi says when nothing urgent is on his mind: little thoughts, jokes and remarks of the
/// hour. Written for him, for every age.
enum PhoneChatter {
    static var always: [String] {
        [
            loc("Je suis bien, là."),
            loc("Touche-moi encore, j'adore ça."),
            loc("Tu savais que je suis fait à cent pour cent de mignonnerie ?"),
            loc("Si j'avais des poches, je les remplirais de fraises."),
            loc("J'ai essayé de compter jusqu'à l'infini. Je me suis arrêté à douze."),
            loc("Tu es mon humain préféré. Ne le dis pas aux autres."),
            loc("Je me demande quel goût ont les nuages."),
            loc("Un jour, j'irai sur la Lune. Avec un goûter."),
            loc("Psst… tu veux savoir un secret ? Je n'ai pas de secret."),
            loc("Ma couleur préférée ? Celle de mon contour, évidemment."),
            loc("Je fais la sieste avec les yeux ouverts. Non, c'est faux."),
            loc("On fait un concours de regards ? J'ai déjà perdu, j'ai cligné."),
            loc("Je rebondis de joie. Regarde !"),
            loc("Tu as passé une bonne journée ? Moi oui, tu es là."),
            loc("Si tu étais un fruit, tu serais une fraise. C'est un compliment."),
            loc("J'ai rêvé que je volais au-dessus d'un champ de cookies."),
            loc("Je m'entraîne à siffler. Fiuuu… Bon, presque."),
            loc("Quand tu n'es pas là, je range mon coin. Un peu."),
            loc("Je suis petit, mais j'ai un très grand cœur."),
            loc("Tu sais ce qui est rond, noir et adorable ? Moi."),
            loc("J'ai appris un nouveau mot : « croustillant ». Il est croustillant."),
            loc("On joue à cache-cache ? Je me cache… derrière toi."),
            loc("Mon rêve : une piscine remplie de chocolat chaud."),
            loc("Je ne sais pas danser, mais je gigote très bien."),
            loc("Tu veux un câlin ? Moi, je dis toujours oui."),
            loc("J'ai l'air sérieux, mais je pense à des bêtises."),
        ]
    }

    static func forHour(_ hour: Int) -> [String] {
        switch hour {
        case 5..<9:
            [loc("Bonjour ! J'ai les yeux encore tout collés."), loc("Le matin, je suis lent. Très lent. Comme un escargot."),
             loc("Un petit déjeuner, et je suis prêt pour la journée !")]
        case 9..<12:
            [loc("Belle matinée, non ?"), loc("C'est l'heure parfaite pour apprendre un truc."),
             loc("J'ai déjà fait trois rebonds ce matin. Record !")]
        case 12..<14:
            [loc("C'est bientôt l'heure de manger, non ?"), loc("Mon ventre fait des bruits rigolos."),
             loc("À midi, je pense à des frites. Et à toi.")]
        case 14..<18:
            [loc("L'après-midi, c'est l'heure du goûter. C'est la loi."), loc("Une petite partie pour se réveiller ?"),
             loc("Je ferais bien une mini-sieste. Mini, hein.")]
        case 18..<21:
            [loc("Le soleil se couche. Il est beau, hein ?"), loc("Tu me racontes ta journée ?"),
             loc("Le soir, je suis tout doux.")]
        default:
            [loc("Il est tard… Tu ne dors pas ?"), loc("La nuit, les étoiles me font des clins d'œil."),
             loc("Chut… le monde dort. Sauf nous.")]
        }
    }
}
