# Tools

## Rebuild the dictionary

```
python3 -m venv .venv
.venv/bin/pip install wordfreq==3.1.1
.venv/bin/python Tools/build_dictionary.py
swift test --package-path Engine
```

This downloads SCOWL 2020.12.07 from SourceForge, checks its SHA-256, and writes `Engine/Sources/Engine/Resources/dictionary.bin`. The output is the same byte for byte on every run, so a rebuild with no input changes shows no diff. Add words SCOWL lacks to `extra-words.txt`.

Record every data source's license in `SOURCES.md`.
