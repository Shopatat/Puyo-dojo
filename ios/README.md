# Puyo Dojo, appli iPhone / iPad

Coquille native autour du Dojo web (toutes les pages `../*.html`, icônes et scripts de la racine sont copiés dans l'appli à chaque compilation, rien à dupliquer).
La manette est lue par iOS (framework GameController) et transmise à la page comme une manette « standard » : ça contourne le bug de Safari qui bloque les manettes Bluetooth dans les sites ajoutés à l'écran d'accueil.

## Installer avec un Mac (compte Apple gratuit)
1. Installer Xcode (App Store), ouvrir `ios/PuyoDojo.xcodeproj`.
2. Cible PuyoDojo > Signing & Capabilities : choisir ton équipe (ton identifiant Apple). Si l'identifiant est pris, changer le Bundle Identifier.
3. Brancher l'iPhone, activer le Mode développeur (Réglages > Confidentialité et sécurité), puis ▶︎.
Avec un compte gratuit, l'appli expire au bout de 7 jours : relancer ▶︎ pour la renouveler.

## Installer sans Mac (compte Apple Developer payant, TestFlight)
Le workflow GitHub `Appli iOS` compile sur un Mac de GitHub et envoie sur TestFlight si ces secrets existent :
`APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (clé API App Store Connect, rôle Admin, contenu du .p8).
L'appli doit d'abord être créée dans App Store Connect avec le Bundle ID `io.github.shopatat.puyodojo`.
