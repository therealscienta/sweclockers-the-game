# Dev log

One row per session. "What went wrong" is required by the contest, so be honest and specific.

| Date | Module | What I tried | What went wrong | Fix | Lesson |
|---|---|---|---|---|---|
| 2026-10-17 | Planning | Master plan v0.1 from the brief | The brief left engine blank and the first plan assumed a single top-down mode, but the real design is a hybrid with several modes, which changed scope and milestones | Plan v0.2 with an `EncounterManager` and a fallback for the platformer | Lock the genre before sizing scope |
| 2026-10-17 | Research | Checked the PSU article behind the "burst into flames" joke | The article describes a burnt-electronics smell, not flames | Joke kept as exaggeration with a parody brand name | Verify a source before building a joke on it |
| 2026-10-17 | Design | Encounter matrix in plan v0.2 (trolls turn-based, bots and PSU boss side-scroll, final boss turn-based) | The mapping was a guess. The real design is regular trolls and bots turn-based, every boss side-scrolling | Plan v0.3 with 4 boss stages and a GPU boss | Ask before locking a mapping, and keep the mode per encounter as data so a change costs a data edit |
