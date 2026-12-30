# localise-them
localise devices BT around you


## Localise them (iPhone)

Retrouve un appareil Bluetooth égaré : la couleur, le chiffre et les bips suivent la force du signal. L'app peut aussi prévenir quand un appareil choisi arrive. La liste se classe seule par type d'appareil (audio, montres, TV…) ou par force du signal.

- `Noyau` : calcul du signal, type d'appareil et règles d'alerte, testés avec `swift test`
- `App` : interface SwiftUI et écoute Bluetooth
- `.github/workflows` : compilation automatique, qui produit `Localise-them.ipa` (non signé)

Polices Unbounded et Instrument Sans sous licence SIL OFL 1.1.
