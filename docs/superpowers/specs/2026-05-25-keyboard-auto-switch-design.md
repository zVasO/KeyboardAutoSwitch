# KeyboardAutoSwitch — Document de conception

**Date :** 2026-05-25
**Statut :** Approuvé pour rédaction du plan d'implémentation
**Plateforme :** macOS 14+ (développé/testé sur macOS 26.4, Swift 6.3, Command Line Tools — sans Xcode)

---

## 1. Objectif

Basculer **automatiquement** la disposition clavier (« input source ») de macOS selon le **clavier physique** réellement utilisé :

- Frappe sur le **clavier intégré** (AZERTY) → bascule sur la disposition **Français**.
- Frappe sur le **clavier externe** (QWERTY / US International) → bascule sur la disposition **US**.

Le mapping `clavier → disposition` est **entièrement configurable** depuis une interface native macOS, conforme aux Human Interface Guidelines, pour une expérience immersive.

---

## 2. Problème central et choix d'architecture

Sur macOS, la disposition clavier est un état **global du système**, pas un réglage par périphérique. Le défi technique est donc :

1. **Savoir quel clavier physique a produit une frappe.**
2. **Basculer la disposition globale en conséquence.**

### Approche retenue : Observation seule (Option A)

On **écoute** les événements clavier au niveau matériel via IOKit `IOHIDManager`, qui expose pour chaque événement le périphérique source (VendorID, ProductID, nom). On en déduit le clavier actif, puis on bascule la disposition via Carbon TIS.

**Limite assumée :** la **toute première touche** tapée juste après un changement de clavier est interprétée avec l'**ancienne** disposition, car la bascule s'applique après que la frappe est déjà entrée dans le système. Les frappes suivantes sont correctes. C'est une limite inhérente à cette approche, partagée par les outils existants (ex. Input Source Pro).

**Approches écartées :**
- *CGEventTap (interception)* : pourrait corriger la 1ʳᵉ touche mais ajoute de la latence sur toute la frappe, risque de saccades, et exige l'autorisation Accessibilité en plus. Mauvais rapport bénéfice/risque.
- *Détection par branchement/débranchement* : ne couvre pas l'usage en alternance sans débrancher.

---

## 3. Frameworks utilisés

| Besoin | Framework / API |
|---|---|
| Détection du clavier source à la frappe | IOKit — `IOHIDManager`, `IOHIDValue`, `IOHIDDevice` |
| Lister / lire / sélectionner les dispositions | Carbon — Text Input Services (`TISInputSource`, `TISSelectInputSource`, `TISCreateInputSourceList`) |
| Interface | SwiftUI (`MenuBarExtra`, `Settings`/fenêtre, `Table`, `Picker`, `Form`) |
| Lancement au démarrage | ServiceManagement — `SMAppService.mainApp` |
| Notifications | `UserNotifications` (`UNUserNotificationCenter`) + changement d'icône de barre de menus |
| Persistance | `UserDefaults` (Codable encodé en JSON) |

---

## 4. Composants

Chaque composant a une responsabilité unique, une interface claire, et est testable isolément quand c'est pertinent.

### 4.1 `InputSourceManager` (couche Carbon TIS)
- **Rôle :** abstraction des dispositions clavier.
- **Expose :**
  - `availableLayouts() -> [KeyboardLayout]` : dispositions de saisie installées et sélectionnables (id, nom localisé, icône si disponible).
  - `currentLayoutID() -> String?` : disposition active.
  - `select(layoutID: String) -> Bool` : active une disposition via `TISSelectInputSource`.
- **Dépend de :** Carbon (`TISInputSource`).
- **Modèle :** `KeyboardLayout { id: String, localizedName: String, isSelectable: Bool }` (l'`id` est le `kTISPropertyInputSourceID`, stable et persistable).

### 4.2 `KeyboardMonitor` (couche IOKit HID)
- **Rôle :** détecter les claviers branchés et signaler quel appareil produit des frappes.
- **Expose :**
  - `start()` / `stop()`.
  - `connectedDevices: [KeyboardDevice]` (publié, mis à jour au branchement/débranchement).
  - callback / publisher `deviceDidType(KeyboardDevice)` à chaque frappe, **avec debounce** (~150 ms par appareil) pour éviter le spam.
  - `permissionState: .granted | .denied | .undetermined`.
- **Dépend de :** IOKit (`IOHIDManager` configuré sur `usagePage = GenericDesktop`, `usage = Keyboard`).
- **Modèle :** `KeyboardDevice { id: String (VID:PID:locationID), vendorID: Int, productID: Int, productName: String, isBuiltIn: Bool }`.
- **Détail :** on n'utilise pas le mode « seize » (qui bloquerait la frappe) ; uniquement l'observation (`kIOHIDOptionsTypeNone`).

### 4.3 `MappingStore` (persistance — logique pure, testable)
- **Rôle :** stocker et résoudre le mapping et les préférences.
- **Expose :**
  - `layoutID(for deviceID: String) -> String?`.
  - `setLayout(_ layoutID: String?, for deviceID: String)`.
  - `mappings: [DeviceMapping]` (publié).
  - `preferences: Preferences` (publié).
- **Dépend de :** `UserDefaults` (injectable pour les tests).
- **Modèles :**
  - `DeviceMapping { deviceID, deviceName, vendorID, productID, layoutID: String? }`.
  - `Preferences { isEnabled: Bool, startMonitoringOnLaunch: Bool, launchAtLogin: Bool, showNotifications: Bool }`.

### 4.4 `SwitchCoordinator` (logique métier — testable)
- **Rôle :** décider et exécuter les bascules.
- **Logique :** sur `deviceDidType(device)` → si `preferences.isEnabled` ET `mapping` existe pour l'appareil ET `mappedLayout != currentLayout` → `InputSourceManager.select()` → déclenche notification si activée.
- **Dépend de :** `KeyboardMonitor`, `MappingStore`, `InputSourceManager`, `NotificationService`.
- **Testabilité :** la fonction de décision `resolveSwitch(device, currentLayout, mappings, isEnabled) -> String?` est pure et couverte par tests unitaires.

### 4.5 `LoginItemManager`
- **Rôle :** activer/désactiver le lancement au démarrage via `SMAppService.mainApp.register()` / `.unregister()`. Reflète l'état réel du système.

### 4.6 `NotificationService`
- **Rôle :** notification brève au changement (libellé anglais, ex. « Switched to French ») si activée, et fournit l'état pour l'icône de barre de menus.

### 4.7 `AppState` (ObservableObject)
- **Rôle :** point d'entrée unique reliant les composants pour SwiftUI ; expose l'état global, l'interrupteur marche/arrêt, l'état d'autorisation, la disposition courante.

---

## 5. Interface utilisateur (native macOS, conforme HIG, immersive)

Langue de l'interface : **anglais** (tous les libellés visibles — menus, onglets, boutons, messages — sont en anglais ; chaînes centralisées pour localisation future).

### 5.1 Barre de menus — `MenuBarExtra`
- Icône SF Symbol (`keyboard`) dont l'état reflète : actif / suspendu / autorisation manquante (icône barrée).
- Menu (libellés en anglais) :
  - En-tête : disposition actuelle + dernier clavier détecté (ex. « Current: French » / « Last: Apple Internal Keyboard »).
  - **Interrupteur global** : toggle « Automatic Switching ».
  - « Settings… » (⌘,) — ouvre la fenêtre de configuration.
  - « Quit ».

### 5.2 Fenêtre Réglages — esthétique native immersive
Style conforme HIG, avec une barre latérale d'onglets façon Réglages Système macOS (`TabView` style `.sidebar` ou sections `Form` groupées), matériaux translucides natifs, typographie système, espacements standard, SF Symbols, prise en charge clair/sombre automatique.

- **Onglet « Keyboards »** — cœur de la configuration :
  - `Table` SwiftUI native listant chaque clavier détecté : colonnes Name · Type (Built-in/External) · `Picker` de disposition (French, U.S., U.S. International, None…).
  - Indicateur visuel de l'appareil **actuellement actif** (mise en surbrillance temps réel).
  - Ligne en état d'erreur si une disposition mappée a été désinstallée.
  - État vide soigné (« No keyboards detected — check Input Monitoring permission »).
- **Onglet « General »** :
  - « Launch at login » (toggle → `LoginItemManager`).
  - « Start monitoring on launch » (toggle).
  - « Show notifications » (toggle).
- **Onglet « Permissions »** :
  - État de l'autorisation « Input Monitoring » avec pastille de statut.
  - Bouton « Open System Settings » (URL `x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent`) + instructions claires.

### 5.3 Premier lancement
Si l'autorisation est absente : panneau d'accueil expliquant pourquoi elle est nécessaire et bouton direct vers le bon volet des Réglages Système.

**Pré-remplissage intelligent du mapping :** au tout premier lancement (mapping vide), pour chaque clavier détecté, `MappingStore` propose un défaut modifiable :
- Clavier **intégré** (`isBuiltIn == true`) → disposition **French** (premier identifiant de disposition française installé, ex. `com.apple.keylayout.French`).
- Clavier **externe** → **U.S. International** si installée, sinon **U.S.**
- Si la disposition cible n'est pas installée → laisser « None » (pas de bascule) plutôt que deviner faux.

Le défaut est appliqué **par appareil, la première fois qu'il est vu** (et non via un drapeau global unique). Ainsi un clavier externe branché plus tard reçoit aussi son défaut U.S. International. Une fois qu'un appareil a un mapping (même « None » choisi explicitement), l'app ne le ré-écrase plus : l'utilisateur garde la main.

---

## 6. Flux de données

```
IOHIDManager (frappe matérielle)
      │  identifie VID/PID/nom
      ▼
KeyboardMonitor.deviceDidType(device)   ── (debounce ~150 ms)
      ▼
SwitchCoordinator
      │  consulte MappingStore (mapping + isEnabled)
      │  compare à InputSourceManager.currentLayoutID()
      ▼  (si différent)
InputSourceManager.select(layoutID)  →  NotificationService  →  icône + notif
```

---

## 7. Permissions

- **Surveillance des entrées** (TCC `kTCCServiceListenEvent`) : requise pour qu'`IOHIDManager` reçoive les frappes.
- Détection au lancement et affichage non bloquant si absente.
- Bundle `.app` **signé ad-hoc** (`codesign -s -`) : l'autorisation persiste tant que le binaire/chemin ne change pas. Documenté pour l'utilisateur (re-build = ré-autoriser).

---

## 8. Gestion des erreurs

| Cas | Comportement |
|---|---|
| Disposition mappée désinstallée | Ligne signalée en erreur ; aucune bascule ; pas de crash. |
| Autorisation absente/révoquée | Icône « inactif », message explicatif, surveillance suspendue. |
| `TISSelectInputSource` échoue | Log, pas de crash ; réessai à la frappe suivante. |
| Aucun clavier détecté | État vide guidé. |

---

## 9. Stratégie de test

- **Tests unitaires (XCTest dans le package SPM)** sur la logique pure :
  - `MappingStore` : set/get, persistance, encodage/décodage.
  - `SwitchCoordinator.resolveSwitch(...)` : table de décision (mapping présent/absent, désactivé, déjà sur la bonne disposition, appareil inconnu).
- **Vérification manuelle** (matériel requis, non simulable) : `KeyboardMonitor` (IOKit) et `InputSourceManager` (TIS) — protocole de test manuel documenté dans le README.

---

## 10. Structure du projet & livraison (sans Xcode)

```
KeyboardAutoSwitch/
├── Package.swift                  # SPM, exécutable macOS
├── Sources/KeyboardAutoSwitch/    # code Swift (composants + UI SwiftUI)
├── Tests/KeyboardAutoSwitchTests/ # XCTest (logique pure)
├── Resources/Info.plist           # LSUIElement=true, usage descriptions
├── scripts/build-app.sh           # swift build -c release → assemble .app → codesign -s -
├── Makefile                       # cibles: build, run, app, test, clean
├── README.md                      # install, autorisation, protocole de test manuel
└── docs/superpowers/specs/        # ce document + plan d'implémentation
```

- `build-app.sh` : compile en release, crée l'arborescence `KeyboardAutoSwitch.app/Contents/{MacOS,Resources}`, copie le binaire et l'`Info.plist`, signe ad-hoc.
- Résultat : `KeyboardAutoSwitch.app` à glisser dans `/Applications`, puis autoriser « Surveillance des entrées ».

---

## 11. Hors périmètre (YAGNI pour le v1)

- Correction de la première touche après bascule (limite assumée de l'Option A).
- Basculement par application (per-app), à la différence du per-device.
- Raccourci clavier global de bascule manuelle.
- Signature Developer ID / notarisation (distribution publique).
- Localisation au-delà du français (préparée mais non fournie).
