# Plan : Yumi compagnon sur iPhone

Décidé le 1er décembre 2026, d'après les maquettes validées de `design/refonte-ile/compagnon.html`.

Sur iPhone, Yumi devient un compagnon de poche pour le grand public, sans aucun lien avec le Mac. On s'occupe de lui, il nous apprend une anecdote par jour, il monte de niveau et il évolue. L'app Mac ne change pas.

## Ce qu'on garde et ce qu'on enlève

On garde :
- le personnage natif de `Sources/App/Character` : `BotEngine`, les poses, les scènes, et les costumes de `YumiCostumes`, qui suivent déjà le regard ;
- le son (`SoundEngine`) ;
- l'ouverture (`PhoneSplash`) ;
- le thème (`PhoneTheme`) ;
- l'extension de notifications et les widgets (on les réutilise).

On retire de la cible `YumiPhone` (le code reste dans l'historique git) :
- le lien iCloud avec le Mac (`PhoneLink`, `PhoneLinkView`, `PhoneLinkCelebration`) ;
- les validations et les agents (`PhoneApprovals`, `PhoneAgentsView`, `AgentRuntime`, `Permissions`) ;
- les modules Mail, GitHub, Agenda, Météo, Notes, l'onglet « Mon Mac » et le chat libre (`PhoneChat`, `PhoneBrain`).

Les permissions Calendrier, Micro et Reconnaissance vocale sortent aussi de `InfoPhone.plist`. Un compagnon n'en a pas besoin, et App Review est plus simple sans.

## Architecture

Un nouveau dossier `Sources/App/Companion/` contient le modèle du jeu, en Swift pur, sans vue ni AppKit, testable dans `YumiTests` :

- `Needs` : faim, sommeil, propreté, humeur, santé. Ils baissent avec le temps réel, calculés à chaque ouverture à partir de la dernière visite, sans tâche de fond. Ils jouent les uns sur les autres (sale trop longtemps, la santé baisse). Il ne meurt jamais : au pire, il boude.
- `Progress` : XP, niveau, table des récompenses par niveau, succès, série de jours (attention aux fuseaux horaires et au passage de minuit).
- `Evolution` : stade (bébé, enfant, ado, adulte, rares) et score des trois branches d'ado, nourri par les soins (plats variés pour Gourmand, jeux pour Sportif, anecdotes et quiz pour Savant).
- `Inventory` : pièces, objets possédés, tenue portée (un objet par emplacement : contour, tête, visage, cou, corps).
- `Tastes` : ses goûts, découverts plat par plat, et ses demandes du moment (« J'ai envie de sucré »).
- `Catalog` : tout le contenu, lu depuis des fichiers JSON dans `Resources/companion/` : plats, tenues, câlins, jeux, récompenses, anecdotes avec leur quiz. Ajouter du contenu revient à éditer des données, pas du code.
- `CompanionStore` : la sauvegarde, en JSON local dans Application Support. Pas de compte, pas de serveur, pas de télémétrie. Une sauvegarde iCloud facultative pourra venir plus tard.

Côté dessin, dans `Sources/App/Character` :
- les stades d'évolution : yeux plus grands et petite pousse pour le bébé, joues, bandeau ou lunettes et antenne pour les branches d'ado, étoiles pour l'adulte, contour cosmique pour une forme rare. C'est le même Yumi retouché, jamais un autre personnage ;
- les costumes passent d'un seul `YumiCostume` à une tenue par emplacements qui se combinent. Les nouveaux accessoires sont dessinés en code, comme les actuels.

Les écrans iPhone sont dans `Sources/iOS/Companion/`.

## Ordre de travail

1. **Le ménage** : la branche `yumi/compagnon`, les écrans Mac retirés de la cible, des onglets vides (Yumi, Placard, Jeux, Garde-robe, Carnet). Les builds Debug, App Store et iPhone passent sans avertissement.
2. **Le modèle du jeu** : `Companion/` avec ses tests (baisse des besoins, montée de niveau, branches d'évolution, série de jours, demandes satisfaites). Rien à l'écran encore.
3. **L'accueil** : Yumi, ses 5 besoins, sa demande du moment, et les tiroirs Manger, Câlin, Soins et Dodo. C'est la boucle de base.
4. **L'anecdote du jour** : la conversation guidée, la récompense, puis le quiz du lendemain. Avec la notification du matin, en local.
5. **Les niveaux et les évolutions** : le chemin des récompenses, l'arbre et le moment d'évolution animé.
6. **Le placard et la garde-robe** : les rayons, les achats en pièces, la cuisine, les tenues qui se combinent.
7. **Les jeux et les câlins** : Attrape-fraises d'abord, puis les autres jeux un par un.
8. **Les widgets** : l'humeur de Yumi et l'anecdote du jour sur l'écran d'accueil.

## Première version pour TestFlight (étapes 1 à 5)

- Niveaux 1 à 25, jusqu'à la première évolution (ado, trois branches).
- Plus de 120 anecdotes vérifiées (136 aujourd'hui), avec leur quiz, en français et en anglais.
- Environ 60 plats, 80 pièces de garde-robe, 12 câlins, 1 jeu.
- Le reste arrive ensuite par lots de contenu, sans changer le code.

## Décisions du 1er décembre 2026

- **Gratuit au départ.** Pas d'achat intégré : les pièces se gagnent seulement en jouant. Si l'app marche, on ajoutera une partie payante plus tard ; la boutique de pièces est pensée pour pouvoir l'accueillir sans tout refaire.
- **On garde l'app TestFlight actuelle** (même identifiant, même fiche) et on en change tout le contenu. La fiche App Store, les captures et la description seront à refaire.
- **Pour tous les âges**, des enfants aux adultes. Le ton, les anecdotes et les textes restent adaptés aux enfants (classement 4+). Pas de lien externe, pas de publicité, pas de collecte de données. Le jour où on ajoute des achats, ils passeront derrière un contrôle parental (par exemple, une question pour adulte avant l'achat).
- **Français et anglais dès la première version.** Chaque texte et chaque anecdote existe dans les deux langues, dans le catalogue des chaînes déjà utilisé par l'app (`Localizable.xcstrings`) et dans les fichiers JSON du contenu.
