# Codex Catalogue

A fictional lore archive and memory-transcription platform built with Flutter, Riverpod, and Firebase.

## Features

- **Atmospheric Landing & Ritual Transitions**: Opens with an arcane backdrop, ethereal mist, floating runes, and a GPU-cached startup preloader (`CodexPreloader`) for smooth ritual page transitions.
- **Grand Archive**: Browse catalogued entries across four divisions — **Artifacts**, **Realm**, **Groups of Interest**, and **Entities** — with search, sorting, featured chapters, anomaly class filtering (`Beneficial`, `Harmless`, `Cursed`, `Dangerous`, `???`), and dynamic historical era filters.
- **Truth Gate & Ritual Authentication**: Guests can browse titles and summaries, while reading full dossiers requires receiving *The Mark of Codex Catalogue* via custom ritual transitions.
- **Immersive Reading Portal**: Read full dossiers with custom per-entry backdrops, animated `CodexMarkup` effects, cross-log hyperlinks, appended memorandums, and Truth Points voting.
- **Clairvoyance Studio (Transcribe)**: Single-page dossier composer with reorderable sections, custom backdrop & color customizer, relic image cropping, fullscreen editor, local draft auto-save, and inline `CodexMarkup` (`[font=...]`, `[size=...]`, stacked `[fx=glow,shake,glitch,whisper,redacted]`, and `[link=...]`).
- **Personal Vault**: Bookmark entries (`★`) and cache transcripts plus relic illustrations (`⇩`) locally for offline reading.
- **Sanctum & The Council**: Manage Seeker rank and Truth Points, switch themes (**Dark**, **Light**, **Papyrus**), configure GitHub relic image storage, and review/canonize pending submissions with 4-digit artifact codes (`Artifact [0417]`).
- **About Us & Hierarchy Tarot**: Interactive layered-SVG Tarot gallery presenting the Codex Catalogue hierarchy — **Seeker**, **The Vanguard** (*Adventurer, Enforcer, Architect, Observer*), **The Scholar** (*Seer, Sage*), **Inquisitor**, **Overseer**, and **???**.

## Tech Stack

- **Framework**: Flutter 3.x / Dart 3.x
- **State Management**: `flutter_riverpod`
- **Routing & UI**: `go_router`, `google_fonts`, `flutter_svg`, `material_ui`
- **Backend**: Firebase Auth & Cloud Firestore (with offline seed fallbacks)
- **Asset Storage**: GitHub Contents API (`flutter_secure_storage` + `http` + `image_picker`)
- **Local Persistence**: `shared_preferences`, `path_provider`, `cached_network_image`

## Getting Started

1. **Install dependencies**:
   ```bash
   flutter pub get
   ```
2. **Configure Firebase & GitHub Relic Storage** *(optional — offline seed data works out of the box)*:
   See [SETUP.md](SETUP.md) for Firebase project linking, Firestore rules, initial `lore_config`, and GitHub PAT setup.
3. **Run the app**:
   ```bash
   flutter run
   ```
4. **Run tests**:
   ```bash
   flutter test
   ```
   Unit and widget tests live under `test/unit/` (markup, backdrop styles, lore entries, artifact/GitHub helpers, page transition cache, truth points) and `test/widget/`.

## Project Structure

```text
lib/
├── core/
│   ├── markup/       # CodexMarkup parser & editing controller
│   ├── media/        # Relic image processor
│   ├── startup/      # Startup preloader & animation cache warmup
│   └── theme/        # Dark, Light & Papyrus palettes, anomaly tokens, theme builder
├── features/
│   ├── about/        # Hierarchy Tarot gallery & role detail views
│   ├── archive/      # Archive hub, divisions, seed data & cross-log navigator
│   ├── auth/         # Truth Gate auth & Mark ritual overlay
│   ├── council/      # Council Chamber moderation & canonization
│   ├── landing/      # Arcane backdrop, ethereal mist & floating letters
│   ├── reader/       # Dossier reader screen
│   ├── sanctum/      # User profile, theme switcher & settings
│   ├── transcribe/   # Clairvoyance Studio, cropper, backdrop & memorandum editors
│   └── vault/        # Offline bookmarks & cached dossiers
├── models/           # AppUser, Artifact, CodexBackdropStyle, LoreConfig, LoreEntry
├── providers/        # Riverpod state & stream providers
├── services/         # Auth, Firestore, GitHub image commit, local Vault storage
├── widgets/          # Ambient shell, reading portal, rich text, floating runes
├── firebase_options.dart
└── main.dart           # App entry point & responsive navigation shell
```
