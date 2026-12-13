# 6 - Keep Godot import metadata on LF

Git now checks out *.import files with LF so Godot can reimport assets
without marking unchanged metadata as modified on Windows.

Regression check on Windows with core.autocrlf=true
1. Clone the branch into a fresh directory.
2. Run git ls-files --eol -- '*.import' and verify every working copy uses LF.
3. Run the headless Godot import and verify git status --short prints nothing.
4. Check the import log for script errors and run the GUT suite.

Only Git checkout behavior changes. Existing CRLF copies may need a fresh
checkout. No gameplay changes or follow-up work.
