Materiały na zajęcia z _Generatywnej Sztucznej Inteligencji_ w ramach studiów podyplomowych  [Przetwarzanie danych - Big Data](https://podyplomowe.wmi.amu.edu.pl/kierunki/przetwarzanie-danych-big-data/). Wersja video *wykładów* opartych o zawarte skrypty jest dostępna w serwisie YouTube na [tej playliście](https://www.youtube.com/playlist?list=PLL3-3m0jNaWnYW_62xZPeKuicpNA98JJD). Slajdy można znaleźć [tutaj](https://docs.google.com/presentation/d/1mPK6aJ6O8-U1BO0on-AvEhJlsq7YloOLVfLQ7lsVBJU/edit#slide=id.g322d92d1e09_0_0).

**Od czego zacząć:** [Docker i notebooki](workspaces/main/000-01.%20Docker%20i%20notebooki.md), czyli jak uruchomić środowisko i pracować z notebookami w przeglądarce albo w VS Code.

## Nowa numeracja materiałów

Od 31 grudnia 2026 numer na początku nazwy pliku to numer filmu w kursie. Starsze filmy pokazują jeszcze poprzednie nazwy:

| Temat | Numer w starszych filmach | Obecny numer |
|-------|---------------------------|--------------|
| Podstawy LLM | `001-01`, `001-02` (wcześniej też `001-03`) | `002` |
| Modele reasoningowe | `001-03`, `001-04` (wcześniej `001-04`, `001-05`) | `003` |
| Generowanie obrazów | `002` | `004` |
| Function calling | `003` | `005` |
| Structured outputs | `004` | `006` |
| Chain-of-thought | `005` | `003`, a dawne notebooki są w folderze `stare_chain-of-thought` |
| Agenci | `006` | `007` |
| MCP | `007` | `008` |
| RAG | `008` | `009` |
| DSPy | `009`, `010-03` | `011` |
| Bielik | `010` | `010` (bez zmian) |

**Jeśli masz już to repozytorium na swoim komputerze**, przed pobraniem zmian skopiuj notebooki, które u Ciebie się zmieniły, pod własnymi nazwami. Pokazuje je polecenie `git status`. Potem przywróć oryginały i pobierz nową wersję. Uwaga: `git restore` usuwa zmiany w oryginalnych plikach, więc najpierw zrób kopie.

```bash
git restore workspaces
git pull
```

Zajęcia są prowadzone przez:

- Krzysztofa Jędrzejewskiego [[Github](https://github.com/kjedrzejewski)] [[LinkedIn](https://linkedin.com/in/kjedrzejewski/)]