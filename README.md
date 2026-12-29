# localise-them
localise devices BT around you


## Localiser like (iPhone)

Retrouve un appareil Bluetooth égaré : la couleur, le chiffre et les bips suivent la force du signal. L'app peut aussi prévenir quand un appareil choisi arrive.

- `Noyau` : calcul du signal et règles d'alerte, testés avec `swift test`
- `App` : interface SwiftUI et écoute Bluetooth
- `.github/workflows` : compilation automatique, qui produit `Localiser-like.ipa` (non signé)

Polices Unbounded et Instrument Sans sous licence SIL OFL 1.1.
