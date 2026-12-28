# Changelog

Notable changes are recorded here. Version numbers follow `MAJOR.MINOR.PATCH`; v0.x releases may change behavior and data formats.

## [Unreleased]

- Highlight the spoken sentence, click a timestamp to replay it and pause automatic scrolling while browsing. Align existing and new English transcripts locally, saving each completed part without repeating transcription requests.
- Follow Apple Podcasts redirects only for the same show and episode. Detect the actual audio container after download, bound optional cache lookups and keep failed links available for retry.
- Import Apple Podcasts episodes, play local audio at adjustable speeds and jump between chapters, transcript passages and saved vocabulary.
- Read available Apple Podcasts captions or request OpenAI transcription. Completed segments are saved locally so an interrupted job can resume. Export either text version as Markdown with timestamps.
- Bundle 2,000 IELTS study words selected from Word Atlas using NGSL frequency data, with Chinese definitions, usage notes and bilingual examples. [Sources and licenses](Resources/IELTS/SOURCES.md)
- Mix IELTS and personal paper vocabulary in daily recognition and listening practice. A full round has 8 IELTS cards and 12 personal cards. After the daily plan, learners can continue in rounds of 4 and 6. Extra ratings count toward practice and preserve scheduled review dates.
- Show the saved contextual meaning in the vocabulary list and its search results after a word explanation is completed.
- Redesign Mac speaking practice around a live conversation. Coach captions appear as the reply streams, controls stay within reach as messages scroll, and completed turns open directly in the review view.
- Type a message in any speaking-practice mode and hear the coach reply on the same Realtime connection. Keyboard sessions use only the output device. Typed turns can be reviewed and saved alongside the selected paper or vocabulary.
- Keep speaking practice available when macOS cannot start echo cancellation. PaperLingo retries with separate microphone and playback engines and shows device-specific details if both attempts fail.

## [0.4.0] - 2026-11-19

- Start a native speech-to-speech practice session from the sidebar, a paper, a reading selection or a vocabulary entry. Switch among paper discussion, vocabulary practice and free conversation on one Realtime connection.
- Preview selected reference material, interrupt the coach, mute the microphone and end the session. Keep conversation transcripts in memory and save chosen expressions and linked sources to the local library.
- Offer optional text feedback on completed learner turns and explicit vocabulary grades. Schema 6 adds saved expressions with a consistent backup of earlier databases.

Verified a live OpenAI Realtime turn with synthetic English speech. The service detected the utterance and returned input and output transcripts and 0.8 seconds of reply audio. All 58 core checks passed.

## [0.3.1] - 2026-11-19

- Send the original PDF in an inline Responses file input when generating an OpenAI paper summary. Use the paper’s figures, tables, and later pages for the same three-part Chinese summary. Local PDF summaries and web snapshots keep their existing input bounds.
- Mark each summary’s source coverage, distinguish earlier opening summaries from full-PDF results, and continue to index a single Chinese summary per paper.
- Use GPT-6 Luna for translation and word explanations and GPT-6.2 Sol for paper summaries.
- Use GPT-Realtime-2.1 mini for OpenAI narration, with text input and built-in voices.

## [0.3.0] - 2026-11-19

- Choose local models or OpenAI independently for reading translation, paper summaries and vocabulary explanations, and speech. Local processing remains the default.
- Keep the API key in a non-synchronizing macOS Keychain item. Use fixed official endpoints, ephemeral sessions, sanitized errors and Responses requests with `store: false`.
- Generate online explanations on demand, preserve previous summaries and explanations on failure, and stop a paid batch on its first error. Search and embeddings continue to use locally stored Chinese summaries.
- Play OpenAI built-in voices in bounded segments with a short first segment, cancellation and an in-memory audio cache. Personal OmniVoice references are only used for local synthesis.

## [0.2.9] - 2026-11-12

### Fixed

- Normalize a playback copy before both OmniVoice and macOS speech: skip numeric citation markers and parenthetical initialisms immediately following their expanded form. Preserve standalone abbreviations, ordinary parenthetical content, experimental conditions and recognizable mathematical/array contexts.
- Repair PDF line wrapping, soft hyphens, common ligatures and broken words, while retaining common compound hyphens. Track original UTF-16 selection offsets through normalization so wrapped sentences remain complete. Vocabulary contexts recover from their saved source on demand without rewriting historical learning records.
- Resume today's active practice group when returning from another page or using the shortcut/notification. Preserve the current card, queue, progress, mode and revealed answer; mode switches retain the group. An explicit “换一组” control creates a new randomized group. Completed groups remain completed; deleted cards are skipped, and entering on a new day starts that day's group.
- Persist a fixed reference-speaker selection across app launches and engine restarts. Migrate the previous voice identifier on upgrade and use the first catalog entry if no saved identifier is available.

Validation: 47 core checks, 55 isolated native review checks, 60 vocabulary/scheduling/voice checks and 33 Python engine tests passed. Checked numeric citations, CoT/LoRA/RoPE/VAE expansions, preserved conditions and formulas, line-wrap selection offsets, source recovery, page return, completion/deletion handling and voice preference migration. Inspected the small-window review layout and fixed-speaker settings. No new models, database migration or full offline DMG.

## [0.2.8] - 2026-10-27

### Changed

- Today's practice samples up to 20 distinct cards from the entire due vocabulary using weighted random selection. More lapses, repeated lookups, lower learning stages and overdue time increase a card's chance of appearing. Both recognition and listening start a fresh group; an identical previous multi-card order is avoided. Grading advances the existing group without reshuffling, and future due dates retain their intervals.

v0.2.8 validation: Release build, 42 core checks, 42 isolated review checks, 60 isolated vocabulary/scheduling/voice checks and 33 Python engine tests passed. Seeded sampling checks cover selection variety and each unfamiliarity signal; native checks cover group resets, unchanged learning records and stable ordering after grading. Inspected the 860 × 620 review layout. This sampling change requires no model inference or database migration; the full offline DMG remains v0.2.3.

### Added

- Manual reference-speaker picker in Settings → Translation and speech, with the existing preview button. Switching stops playback and cancels queued synthesis before applying the new voice; no engine restart is required. Next launch still randomizes, avoiding the last manually selected voice when alternatives exist.
- Private reference-voice catalog for OmniVoice cloning. Select a reference once per app launch, avoid the previous reference when alternatives exist, and retain it when the owned speech service is paused/restarted for model scheduling. Words and all sentence segments use the selected reference from the first segment.
- Show the selected reference label in settings and playback. Validate catalog/audio checksums, reject stale-service catalog mismatches, reuse encoded prompts in memory, and include reference audio plus its transcript in cache keys. Optional private assets are copied during local builds and excluded from Git.
- One-click vocabulary explanation batch for every word or phrase without a valid cached explanation, across the entire vocabulary regardless of search/filter. Skip cached entries and sentence cards, show progress and success/failure counts, and retain completed results when cancelled or leaving vocabulary.
- Process sequentially and reuse the loaded model within a continuous batch. Unload before foreground translation, speech or research, then resume the unfinished queue once foreground work is idle. Individual failures do not block later entries; another click retries only missing explanations.

Validation: Release build, 36 core checks and 47 isolated vocabulary/model-scheduling checks passed, including native batch-button clicks and rendered 860 × 620 / 1100 × 800 layouts. Three real batch requests took 24.22 / 9.83 / 11.30 seconds; the analysis model remained loaded between requests and was absent after explicit cleanup. Synthetic data only; no new model weights or full offline DMG.

Reference-voice validation: 39 core checks, 33 Python engine checks and 51 native app checks passed. All 10 supplied references generated the same two-sentence English preview with separate caches; repeating a reference reused its cache. The installed app loaded all 10 references and changed its selected identifier after a normal quit/relaunch. Reference transcripts were prepared locally and remain marked for human review; no private recordings or transcription model are included in the source repository.

Manual-speaker validation: Release build and 60 isolated native checks passed, including switching during paused playback and pending model cleanup, preserving playback for unchanged/invalid selections, and avoiding the last manual choice on the next launch. Inspected the rendered settings picker. This UI change uses the previously verified reference-voice engine and cache protocol.

## [0.2.7] - 2026-10-20

### Added

- Contextual vocabulary explanations with the installed Qwen3.6 27B model: concise meaning, interpretation in the saved paper sentence and one usage hint. Reading selections continue to use TranslateGemma alone.
- Automatically explain only the expanded word or phrase after a short debounce, cache it locally, and reuse cached explanations during review without model inference. Preserve the original translation and learning statistics.
- Bounded local input, disabled thinking, limited output, a 45-second inference deadline, explicit retry, cancellation and model unloading. Foreground translation, speech, paper processing and semantic search take priority.
- Compact vocabulary layout with the original sentence, highlighted term, source link and speech controls beside its explanation.
- Database schema 5 adds a separate explanation cache after an automatic consistent backup; version 5 JSON exports include valid cached explanations. Changed contexts, prompts and model signatures invalidate stale results.

### Fixed

- Restore owned speech services independently of a cancelled explanation task, and prevent stopped engine startup from reviving services. Preserve pause requests made while waiting for model cleanup.

Validation: 36 core checks, 29 isolated vocabulary/model-scheduling UI checks and 34 existing review UI checks passed. Three real word/phrase examples took 20.50 / 20.26 / 21.21 seconds with an unloaded model and produced 90 / 90 / 91 characters. Real cancellation and unloading during generation took about 0.39 seconds; real translation after preemption took about 4 seconds including model loading. Owned OmniVoice pause/restore/playback also passed. Synthetic diagnostics are not a general language-quality or hardware-performance guarantee. No new model weights or full offline DMG were generated.

## [0.2.6] - 2026-10-20

### Added

- Highlight the current review word or phrase in its paper context with a pale yellow background and semibold text. Match repeated occurrences without case sensitivity, allow whitespace between phrase terms, and avoid matching inside a longer word.
- Preserve the full selectable source text, original spelling, speech input and existing review layout.

Validation: Release build and the existing 34 native review UI checks passed. Inspected isolated word, phrase and literal-term previews, including uppercase/repeated matches and longer-word exclusions. No database or model changes.

## [0.2.5] - 2026-10-20

### Fixed

- Keep review playback controls in a fixed-size progress row. Generating, playing, pausing, errors and stopping no longer insert bottom space, resize the card or move its scroll position and grading controls.
- Put a prominent green source-sentence speech button beside word pronunciation, before the long context. Saved sentence cards use the same explicit playback label.
- Shorten the review heading to leave more room for the card in small windows. Playback details and full error messages open only when requested.

Validation: 32 core checks, Release build and 34 isolated native review UI checks passed. UI checks compare scroll geometry and grading-region pixels at 860 × 620, 1100 × 800 and 1440 × 900, exercise speech controls with native mouse events and system speech, and inject synthesis states without model inference. Database schema and models are unchanged. The separately distributed full offline DMG remains v0.2.3.

## [0.2.4] - 2026-10-20

### Fixed

- Show complete English selections and translations in independently scrollable popover sections. Keep results visible during wheel/trackpad scrolling, scrollbar dragging, keyboard navigation and window resizing; Escape and explicit dismissal still close them.
- Anchor web selection results to the reading viewport so they remain visible when the text document scrolls.
- Remove review context line limits and make the card scroll within the available window space, keeping reveal and grading controls outside the scroll area.
- Replace the legacy sentence API, which can silently split very long sentences, with adaptive local `NLTokenizer` sentence ranges. Preserve complete contexts without processing an entire ordinary article.
- Recover clipped legacy review contexts from the saved PDF page or web snapshot, using the old fragment to select the right occurrence. Preserve stored lookup and review records when a source is unavailable or ambiguous.

Validation: 32 core checks, Release build and 16 isolated native interface checks passed, including real local translation. Database schema and model weights are unchanged.

## [0.2.3] - 2026-10-16

### Added

- Native selection popovers for PDF and web readers, with translation, speech, slow speech, sentence translation, copy and personal notes. Translations appear beside the selection and work in focus mode.
- Locally built full offline DMG with all research, retrieval, translation and speech models, updated installation instructions and checksum verification. Use LZFSE compression for the macOS 14+ target; the model image is distributed separately from GitHub source archives.

### Changed

- Replace the research library's stacked banners and always-visible filters with a compact search toolbar. Move filters and sorting into a popover, and make summaries the default paper detail.
- Remove the duplicated paper list from library navigation, shorten detail headers, collapse search excerpts and summary metadata, and retain a list/detail switch for narrow windows.
- Show selection actions after mouse release; dismiss them on scrolling, resizing, outside clicks or Escape without moving the document.
- Retain the first-three-page summary pipeline, model weights and database schema 4.

Interaction design and manual verification: [v0.2.3 layout](docs/V0.2.3_LAYOUT.md).

Release validation also passed 26 model-free Python regression checks. The CI workflow remains an opt-in example and is not enabled.

## [0.2.2] - 2026-10-16

### Changed

- Read only the first three physical PDF pages; use a bounded opening excerpt for web documents. Library opening and index rebuilding never scan PDF text.
- Generate motivation, core method and reported results in Chinese with one local Qwen3.6 request and a fixed JSON prompt. Explicitly mark results absent from the supplied opening.
- Build exactly one vector from each current Chinese summary. Exclude original text, titles, manual metadata and personal notes from embedding input; papers without summaries remain available through keyword search.
- Remove the experiment/evidence tab and automatic experiment extraction. Schema 4 backs up the database, then clears retired experiment and full-text caches while preserving papers, notes and learning records.
- Export version 4 JSON and summary-focused Markdown without experiment records.

Implementation scope: [v0.2.2 plan](docs/V0.2.2_PLAN.md).

## [0.2.1] - 2026-10-16

### Added

- Evidence ledger and structured experiment records saved before Chinese overview generation, with source-page links, literal numeric values, independent review status and evidence-based personal notes.
- Streaming experiment extraction with partial JSON recovery, bounded evidence batches, reusable extraction cache and targeted retries.
- Pinned local Qwen3 Reranker 0.6B, with CPU/MPS inference and offline packaging/license support.
- Version 3 JSON export and Markdown exports containing experimental evidence and review state.

### Changed

- Generate an overview from saved records instead of repeated hierarchical merging. A 22-page cold diagnostic took 8m52s and two model calls, compared with the previous approximately 52.6-minute resumed run; timing excludes semantic indexing and is not a general performance guarantee.
- Index each paper once using its AI overview, title, classification and personal notes. Remove page-level vectors and source-text search indexing; keep original sources for reading and evidence verification.
- Fuse keyword/vector candidates and locally rerank papers, reject weak matches, and show title/manual-record fallback when an overview is missing.
- Automatically back up schema upgrades and reclaim retired index storage where SQLite locks permit.
- Atomically replace native executable files while preserving signed bytes; verify normal relaunches after the observed initial installation wait.

Validation scope and limitations are documented in [v0.2.1 verification](docs/VERIFICATION_V0.2.1.md).

## [0.2.0] - 2026-10-15

### Added

- Research library with bibliographic records, categories, tags, favorites, reading states and personal research purpose.
- Independent personal notes for ideas, questions, tasks and reproduction records; selected quotes and source-page links.
- Local structured paper summaries with Qwen3.6 27B Q4, six research topics, matched original quotes and explicit adoption of metadata suggestions.
- CJK keyword search across metadata, notes, summaries and extracted text; multilingual semantic retrieval with Qwen3 Embedding 0.6B.
- Cancellable document processing, resumable map-stage cache, versioned vector indexes and Markdown archive export.
- Evidence-linked partial previews after the first source group, clearly marked until full-document consolidation completes; older complete summaries stay visible during regeneration.
- Transactional v0.1 database upgrade with a consistent pre-upgrade SQLite backup, including committed WAL contents.
- Research model installer with disk preflight, progress reporting, checksum-verified Ollama pulls and interrupted metadata recovery.
- Library and selection-note keyboard shortcuts, compact library navigation and floating processing status while reading.

### Changed

- Open into the research library; retain existing papers, vocabulary, reading positions and reminder preferences.
- Pause owned OmniVoice service during large-model summarization and unload research models after processing.
- Show consolidation layers, source groups and advancing progress while long-document summaries are merged.
- Version offline package names from Info.plist; select required complete models and preflight staging/image space.

### Validation status

- Regression checks: 18 Swift core checks and 23 Python checks passed.
- Isolated native UI: metadata, notes, quote/page capture, unsaved-edit protection, keyword retrieval and Markdown export verified.
- Full 22-page native-app processing completed with 11 matched-source points and one rejected quote; cancellation/resume and manual-record preservation passed.
- Installed self-contained app passed relocated Python/MPS, all model checksums, translation, progressive audio and post-inference signature checks.
- Functional validation does not establish summary accuracy. The long-paper run took about 52.6 minutes after resuming, and detailed experimental comparisons were underrepresented; see [v0.2 verification](docs/VERIFICATION_V0.2.md).

## [0.1.0] - 2026-10-15

### Added

- Native SwiftUI / AppKit reader for selectable-text PDFs and imported web articles.
- Local English-to-Chinese translation with TranslateGemma 4B through Ollama.
- OmniVoice pronunciation, slow playback, voice selection and macOS system voice option.
- Incremental sentence/clause synthesis, streamed audio events and ordered playback.
- Personal vocabulary with lookup frequency, context, source pages and JSON export.
- Recognition and listening practice with spaced review and local daily notifications.
- Collapsible panels, focus mode, keyboard shortcuts and an overlay audio player.
- Self-contained Apple Silicon offline app / DMG build and relocated-runtime verification.
- Repository documentation, MIT source license, third-party notices and a macOS CI template.

### Fixed

- Enlarged control hit targets and removed hidden overlays that intercepted clicks.
- Kept playback status from moving the reading document.
- Stopped stale playback after cancellation or a new speech request.
- Stopped owned model services synchronously when the app exits.
- Pinned Python and OmniVoice downloads to the versions expected by the offline packager; rejected incomplete model snapshots before marking them ready.

### Known limitations

- Apple Silicon / macOS 14+ target; scanned PDF OCR and cloud sync are not implemented.
- Model accuracy and gap-free speech playback are not guaranteed.
- Offline app builds use ad-hoc signing by default and are not Apple-notarized.

[Unreleased]: https://github.com/yuan1615/PaperLingo/compare/v0.4.0...HEAD
[0.4.0]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.4.0
[0.3.1]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.3.1
[0.3.0]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.3.0
[0.2.9]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.2.9
[0.2.8]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.2.8
[0.2.7]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.2.7
[0.2.6]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.2.6
[0.2.5]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.2.5
[0.2.4]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.2.4
[0.2.3]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.2.3
[0.1.0]: https://github.com/yuan1615/PaperLingo/releases/tag/v0.1.0
