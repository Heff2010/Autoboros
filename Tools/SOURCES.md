# Data sources

Every outside data source used to build `Engine/Sources/Engine/Resources/dictionary.bin`, with its license. Add a row before using a new source.

| Source | Version | Used for | License |
|---|---|---|---|
| [SCOWL](http://wordlist.aspell.net/) (Spell Checker Oriented Word Lists) by Kevin Atkinson | 2020.12.07, sizes 10-60, `english` and `american` spellings, categories `words`, `upper`, `proper-names`, `contractions` | The list of valid words | Permissive MIT-like license (copyright notice must be kept). Some parts are public domain. Full text: `Copyright` file in the SCOWL tarball and below. |
| [wordfreq](https://github.com/rspeer/wordfreq) by Robyn Speer | 3.1.1, `zipf_frequency(word, "en")` | Ranking only. Never used to decide whether a word is valid. | Code: Apache-2.0. Data: CC BY-SA 4.0, with attribution terms for SUBTLEX, OpenSubtitles and Google Books Ngrams. |
| `Tools/extra-words.txt` | in this repo | A few words SCOWL lacks (lol, ok, wifi, app) | Ours |

## What this means for the app

- **SCOWL:** keep the SCOWL copyright and permission notice in the app's acknowledgements.
- **wordfreq:** the dictionary file contains frequencies derived from wordfreq's CC BY-SA 4.0 data. The app must credit wordfreq and its sources (SUBTLEX by Marc Brysbaert et al., OpenSubtitles, Google Books Ngrams, Wikipedia, the Leeds Internet Corpus, ParaCrawl), and the frequency data in the file stays under CC BY-SA 4.0. The app's code is not affected. Check this in the Phase 5 license review. A permissively licensed frequency list would remove the share-alike condition.

## SCOWL copyright notice

```
Copyright 2000-2018 by Kevin Atkinson

Permission to use, copy, modify, distribute and sell these word
lists, the associated scripts, the output created from the scripts,
and its documentation for any purpose is hereby granted without fee,
provided that the above copyright notice appears in all copies and
that both that copyright notice and this permission notice appear in
supporting documentation. Kevin Atkinson makes no representations
about the suitability of this array for any purpose. It is provided
"as is" without express or implied warranty.
```

The SCOWL `Copyright` file also credits Alan Beale, the Moby Words II package (public domain), Brian Kelk's UK English Wordlist (public domain) and others. Their notices are in that file.
