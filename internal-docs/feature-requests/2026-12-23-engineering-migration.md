# Engineering migration and internal release

Activating the team leaves local Paseo files in the checkout. An untracked file prevents the verification stamp and blocks the merge. Keep team state local and out of Mac uploads.

- Preserve the approved display, session-only logo dismissal, sleep prevention and Mac controls. Reduce repeated rendering work without changing timing.
- Cover local time rollover, progress and constrained layouts with regression tests.
- Run `bin/check` on the branch and merged commit. Build both apps and smoke-test the clock.
- Release from the checked main branch with `bin/deploy`. Verify the same build number on both platforms, successful processing and access for EVERYWOW Internal. Keep external testing disabled and the existing schedule intact.
