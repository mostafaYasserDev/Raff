# Raff (رفّ): AI Agent Guidelines & Engineering Constitution (دستور الهندسة)

This document is the **single source of truth** for AI agents and human developers working on **Raff (رفّ)**.
Follow every rule strictly to prevent context drift, god classes, regressions, security flaws, and performance degradation.

> **Benchmark References**:
> [AGENTS.md Open Standard](https://agents.md) ·
> [Effective Dart](https://dart.dev/effective-dart) ·
> [Flutter App Architecture Guide](https://docs.flutter.dev/app-architecture) ·
> [Flutter Performance Best Practices](https://docs.flutter.dev/perf/best-practices) ·
> [Riverpod 3](https://riverpod.dev) ·
> [Drift](https://drift.simonbinder.eu) ·
> [Flutter gen-l10n (3.29+ / 3.47)](https://docs.flutter.dev/ui/accessibility-and-internationalization/internationalization) ·
> [OWASP MASVS](https://mas.owasp.org/MASVS/) ·
> [age-encryption](https://age-encryption.org/) ·
> [WCAG 2.1](https://www.w3.org/WAI/WCAG21/quickref/)

---

## 1. Identity & Core Principles

1. **Product Contract (Non-Negotiable)**:
   - Raff is **100% free, ad-free, privacy-first, and offline-first**.
   - **NEVER** add analytics SDKs, ad SDKs, telemetry, or `com.google.android.gms.permission.AD_ID`.

2. **Context Isolation (العزل السياقي)**:
   - Work strictly inside the target feature's boundary. Do **NOT** read or modify unrelated features unless a shared contract in `lib/core/` or `lib/data/` requires it.

3. **Real Cohesion Over Arbitrary Line Limits**:
   - **NEVER** split a class into artificial `part` / `part of` files just to reduce line counts.
   - Split a file only when there is a **genuine responsibility boundary** (e.g., an independent modal/dialog/sheet, a `CustomPainter`, a pure layout calculator, or a service/parser).

4. **Pure Modern Dart 3 (No Code-Gen Trap)**:
   - **NEVER** add `freezed`, `json_serializable`, or `riverpod_generator` without explicit user instruction.
   - Prefer Dart 3 `sealed` classes, `records`, and `switch` expressions.
   - Allowed code-gen is limited to what already exists: `drift_dev` (`app_database.g.dart`) and `flutter gen-l10n` (`lib/l10n/app_localizations*.dart`).

---

## 2. Project Architecture & Dependency Rules

```text
lib/
├── core/                 # Shared contracts, theme tokens, design system, utils, l10n helpers
│   ├── constants/        # layout_breakpoints.dart
│   ├── l10n/             # app_strings.dart (legacy helpers during full ARB migration)
│   ├── theme/            # app_colors.dart, app_design_tokens.dart, app_theme.dart, reading_mode.dart
│   ├── utils/            # file_utils.dart, performance_config.dart
│   └── widgets/          # raff_ui.dart, anchored_menu.dart, motion_widgets.dart, adaptive_shell.dart, ...
├── data/
│   ├── database/         # Drift AppDatabase (app_database.dart + generated app_database.g.dart)
│   └── repositories/     # LibraryRepository, SettingsRepository
├── features/             # Feature-First slices
│   ├── bookmarks/        # Bookmarks & saved highlights view
│   ├── library/          # Shelf views (spine/grid/list), import service, drag/reorder, folders
│   ├── ocr/              # On-device Waraqa ONNX OCR service & model manager
│   ├── quotes/           # Quote Card Studio (paper clip + text card + sharp PNG export)
│   ├── reader/           # PDF reader (pdfrx) & unified Reflow reader (EPUB/DOCX/TXT/MD/FB2/CBZ)
│   ├── settings/         # Telegram/iOS settings hub, subpages, encrypted .raff backup service
│   ├── stats/            # Calm reading statistics
│   └── sync/             # Optional Zero-Knowledge Cloudflare Worker + D1 sync
└── l10n/                 # 8 ARB locales (ar, en, de, fr, es, tr, id, pt) + generated localizations
cloudflare-sync/          # Cloudflare Worker + D1 schema for Zero-Knowledge sync
tool/                     # install_linux.sh
docs/                     # DESIGN_SYSTEM.md
```

### Strict Modularity Rule (No Manual `part` / `part of`)
- Every hand-written `.dart` file **MUST** be a standalone library with explicit `import`s and clean public APIs.
- The **only** permitted `part` / `part of` directives in the repo are Drift's generated pair:
  - `lib/data/database/app_database.dart`
  - `lib/data/database/app_database.g.dart`
- When a barrel file is useful for keeping callers concise (e.g., `settings_subpages.dart`), use explicit `export` statements only — never `part`.

---

## 3. State Management (Riverpod 3.5) & Lifecycle Safety

- Use explicit Riverpod `Notifier` / `AsyncNotifier` classes.
- Handle all 3 async states (`loading`, `error`, `data`) explicitly in UI.
- Pass explicit props and callbacks to extracted widgets — **never** pass private `_updateState` closures across files.
- **NEVER** call `ref.read(...)` or access `BuildContext` inside `dispose()`. Cache needed service references in `initState()` (or `late final`) if cleanup requires them.
- **NEVER** use `BuildContext` after an `await` without checking `if (!mounted) return;` / `if (!context.mounted) return;`.
- **Own controllers & timers locally**: A modal dialog, popover, or bottom sheet that uses a `TextEditingController`, `FocusNode`, or `Timer` MUST own and dispose it inside its own `StatefulWidget` state (see `highlight_action_popover.dart`, `sleep_timer_expired_dialog.dart`) to avoid `use-after-dispose`.

---

## 4. Database (Drift) & User Data Integrity

1. **Zero Data Loss**:
   - Any edit, rename, move, or re-scan of a book **MUST** preserve `contentHash`, highlights, notes, bookmarks, current page, shelves, and reading history.
2. **Safe File Move Order (`moveBookToFolder`)**:
   - Always follow: **copy/move → verify destination exists → update SQLite path inside a `transaction` → delete old file only after DB commit succeeds**.
3. **Custom Order & Pinned Books**:
   - Persist `customBookOrder` and `pinnedBookIds` safely in `SettingsRepository`. Pinned books resist accidental dragging with subtle feedback and a clear message.
4. **Non-Destructive Filters**:
   - Size/page import filters hide books in the UI view layer when toggled; they **NEVER** delete existing books or annotations from SQLite.
5. **Nullable Fields in `copyWith`**:
   - Never rely on `field ?? this.field` when a caller needs to reset a nullable field to `null`. Always add an explicit `bool clear<Field> = false` flag.

---

## 5. UI/UX Design System (Telegram + Apple iOS)

Always read [`docs/DESIGN_SYSTEM.md`](docs/DESIGN_SYSTEM.md) and reuse `lib/core/widgets/raff_ui.dart`, `lib/core/widgets/anchored_menu.dart`, `lib/core/widgets/motion_widgets.dart`, and `lib/core/theme/app_design_tokens.dart` before creating new UI.

### Mandatory Component Mapping
| Avoid (Raw Material) | Use Instead (Raff Design System) |
|---|---|
| Flat `Card` / raw `ListTile` stacks | `InsetGroupedCard` + `InsetGroupedTile` |
| Bare icons or harsh solid circles | `SquircleIconBadge` (`alpha: 0.12–0.16`) |
| `ChoiceChip` / `FilterChip` | `SelectablePill` |
| Harsh solid `ElevatedButton` | `SoftActionButton` |
| Square `Checkbox` | `CircularCheckToggle` |
| Hard-clipped horizontal rows | `EdgeFadeHorizontalList` |
| Raw `showModalBottomSheet` headers | `showRaffBottomSheet` + `AppSheetHeader` (`radiusSheet = 26`) |
| Raw `ScaffoldMessenger.showSnackBar` | `appSnack(...)` (include an Undo action on destructive deletes) |
| Abrupt `AlertDialog` for contextual menus | `showAnchoredMenu` / `showAnchoredSettingsMenu` / `showAnchoredPopover` |
| Heavy solid red delete blocks | Soft Destructive: muted red icon/text on `alpha: 0.10–0.14` tinted surface |

### Theme Separation Rule (CRITICAL)
- **App theme (`Light` / `Dark`)** is strictly independent from **Reader page mode (`Paper` / `Sepia` / `Night`)**.
- Choosing Sepia or Night inside the reader **MUST NEVER** recolor the entire app shell, library, or settings screens.

### Motion, Ergonomics & Visual Restraint
- Wrap interactive cards/buttons with `PressableScale` and subtle `HapticFeedback.selectionClick()`.
- Use `StaggeredEntrance` for entering grids/lists and `AnimatedCollapse` / `AnimatedSize` / `AnimatedSwitcher` for expandable sections using `AppDesignTokens` curves and durations.
- **Sliders (60fps)**: Update local draft state inside `onChanged`; persist to disk/provider **only on `onChangeEnd`**.
- **Reader Settings**: Keep reader settings compact and calm (Apple Books–style expandable pills) — never dump long cluttered control lists over the book.
- **Typography**: Primary font is bundled `ThmanyahSans` with `swsh` feature enabled on display headings, logo, and quote cards.
- **Minimum touch target**: `>= 44×44` dp on interactive controls (WCAG 2.1).

---

## 6. Reader Engines, OCR, Performance & Memory

- **Multi-Format Books (Zero Extra Native Bloat)**: `EPUB`, `DOCX`, `TXT`, `MD`, `FB2`, `CBZ` use pure-Dart `archive` + `xml` inside the unified `ReflowReaderScreen`, gated by user-controlled `enabledFormats` (default: `{'pdf', 'epub'}`).
- **Keep Heavy Work Off the UI Thread**:
  - Use `Isolate.run` for `Argon2id` key derivation, archive decompression, heavy XML/HTML parsing, and image analysis (`PdfLineDetector` Otsu thresholding).
- **Bounded Image Memory**:
  - Pass `cacheWidth` / `cacheHeight` when decoding thumbnails/covers.
  - Stream/cap decoded pages (e.g., 3-page LRU cache for `CBZ`) rather than loading an entire archive into RAM.
- **`pdfrx` Readiness Guard**:
  - Always check `controller.isReady` before calling `globalToDocument()` or reading `document`.
- **Quote Card Sharp PNG Export**:
  - Place `ClipRRect` and `BoxShadow` **outside** the `RepaintBoundary` so exported PNGs have crisp, opaque corners with zero transparent fringes.
- **Immersive Reader Chrome**:
  - Hide system status/battery/clock bars while reading (`_barsVisible == false`) and reveal them only when reader bars are toggled on.

---

## 7. Security, Crypto & Zero-Knowledge Sync

1. **Encrypted `.raff` Backup Format (v2)**:
   - Uses `Argon2id` (OWASP-recommended **19 MiB RAM, 2 iterations**, run in `Isolate.run`) + `XChaCha20-Poly1305` + authenticated header (`AAD`).
   - Enforces a **`16 MB` decompression bomb cap** on import.
   - **Fail-Closed**: Authenticate, decrypt, and validate the full payload *before* applying changes inside a single Drift `transaction`. Never partially apply an invalid backup.
2. **Waraqa OCR Model Downloads (Fail-Closed)**:
   - Always verify `SHA-256` against the manifest. If the hash is missing or mismatches, **reject and delete** the downloaded file immediately.
   - Support pause/resume and graceful offline errors for slow or dropped connections.
3. **Cloudflare Zero-Knowledge Sync (`cloudflare-sync/`)**:
   - The server stores only an opaque encrypted blob (compact `schema: 2`).
   - Sync automatically with debouncing when online; QR pairing supports device linking without server-side passwords.
4. **Known Deferred Hardening (Before Wide Play Store Launch)**:
   - Migrate `syncKey` from plaintext `SharedPreferences` to OS Keystore/Keychain (`flutter_secure_storage`).
   - Configure Android release signing keystore and localized `android:label`.

---

## 8. Localization (ARB / RTL-First)

- **Single Source of Truth**: `lib/l10n/app_ar.arb`, kept in sync across all 8 locales (`ar`, `en`, `de`, `fr`, `es`, `tr`, `id`, `pt`).
- **Modern Flutter 3.29+ / 3.47 `gen-l10n`**:
  - **NEVER** re-enable `synthetic-package` (`flutter_gen`) in `l10n.yaml`.
  - Always import `package:raff/l10n/app_localizations.dart`.
- **No New Hardcoded Copy**: Add new user-facing strings to `app_*.arb` instead of inline Arabic/English literals or `isArabic ?` branches.
- Use directional layout APIs (`EdgeInsetsDirectional`, `AlignmentDirectional`, `BorderRadiusDirectional`) so RTL and LTR render symmetrically.

---

## 9. Practical Patterns (`✅ Do` vs `❌ Don't`)

### 9.1 Standalone Libraries vs Manual `part`
```dart
// ✅ Do: standalone library with explicit imports
import 'package:flutter/material.dart';
import 'package:raff/core/theme/reading_mode.dart';

class AppearanceSettingsPage extends StatelessWidget {
  const AppearanceSettingsPage({super.key});
  ...
}

// ❌ Don't: manual part/part of splitting one screen into hidden scope
part of '../settings_subpages.dart';
```

### 9.2 Controller Lifecycle Ownership
```dart
// ✅ Do: own TextEditingController inside a StatefulWidget
class _NoteEditorState extends State<_NoteEditor> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }
  ...
}

// ❌ Don't: create a controller inside a showDialog/showPopover helper and dispose on Future completion
```

### 9.3 Safe `ref` and `pdfrx` Access
```dart
// ✅ Do: guard readiness and mounted state
if (!mounted || !_pdfController.isReady) return;
final docPoint = _pdfController.globalToDocument(details.globalPosition);
if (docPoint == null) return;

// ❌ Don't: call ref.read(...) inside dispose() or globalToDocument() without isReady
```

### 9.4 Sharp Quote Card Export
```dart
// ✅ Do: shadow & clipping OUTSIDE RepaintBoundary
Container(
  decoration: BoxDecoration(borderRadius: r, boxShadow: shadow),
  child: ClipRRect(
    borderRadius: r,
    child: RepaintBoundary(key: exportKey, child: OpaqueQuoteCard(...)),
  ),
);

// ❌ Don't: wrap ClipRRect + BoxShadow INSIDE RepaintBoundary (produces transparent corner fringes)
```

### 9.5 Nullable `copyWith`
```dart
// ✅ Do: explicit clear flag
Book copyWith({String? author, bool clearAuthor = false}) =>
    Book(author: clearAuthor ? null : (author ?? this.author));

// ❌ Don't: rely on author ?? this.author when callers must clear to null
```

### 9.6 Smooth 60fps Sliders
```dart
// ✅ Do: draft locally on onChanged, persist on onChangeEnd
Slider(
  value: _draftMargin,
  onChanged: (v) => setState(() => _draftMargin = v),
  onChangeEnd: (v) => ref.read(settingsProvider.notifier).setMargin(v),
);

// ❌ Don't: write to SharedPreferences/Drift on every onChanged frame
```

### 9.7 Fail-Closed Verification
```dart
// ✅ Do: delete and throw when hash is missing or mismatched
if (expectedSha256 == null || expectedSha256.isEmpty || actual != expectedSha256) {
  if (await file.exists()) await file.delete();
  throw StateError('SHA-256 verification failed');
}

// ❌ Don't: skip hash verification when metadata is missing or log-and-continue
```

---

## 10. Verification Gate (MUST Run After Code Changes)

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
grep -rnE "^part( of)? " lib/
```

- `flutter analyze --no-pub` **MUST** report **0 errors and 0 warnings**.
  - *Linux note*: If the analysis server emits `OS Error: Too many open files, errno = 24`, filter noise with `| grep -v "errno = 24\|Unhandled handler error\|files, errno"` to inspect real diagnostics.
- `grep -rnE "^part( of)? " lib/` **MUST** return only `lib/data/database/app_database.dart` and `lib/data/database/app_database.g.dart`.
- All tests in `flutter test --no-pub` **MUST** pass. Add focused unit/widget tests for new logic without duplicating existing tests.

---

## 11. Git, Releases & Linux App Relaunch

- **Strict Release Gate**: Do **NOT** bump `version` in `pubspec.yaml`, build Android APKs, or push to GitHub unless the user **explicitly asks**.
- Commit messages must be short, accurate, and describe what actually changed.
- **Linux Installed App Relaunch** (when updating/testing the desktop build):
  ```bash
  ./tool/install_linux.sh
  pkill -x raff || true
  setsid -f /home/mostafayasser/.local/share/raff/raff </dev/null >/dev/null 2>&1
  # Verify the running executable is the installed binary:
  PID=$(pgrep -x raff | head -n 1)
  readlink -f "/proc/$PID/exe"   # MUST equal /home/mostafayasser/.local/share/raff/raff
  ```

---

## 12. Agent Communication & Planning Discipline

- When the user invokes `/plan`, create a concrete plan artifact (`request_feedback: true`) and **wait for explicit approval** before editing repository files.
- **Verify before claiming**: Read files and run commands rather than guessing paths, APIs, or outcomes.
- Respond concisely in **Arabic** with clickable `file://` links for referenced files.
- Surface deferred technical debt honestly (e.g., `syncKey` secure storage, `Isolate.run` offload for `EPUB/DOCX/FB2` parsing & `PdfLineDetector`, Android release signing, deduplicating `test/widget_test.dart`, finishing inline-string → ARB migration).
