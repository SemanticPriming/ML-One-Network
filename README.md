# ML One Network

[![Preregistration DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25075096.svg)](https://doi.org/10.5281/zenodo.25075096)

This repository contains the materials, stimuli, and tasks for the ML One Network project — a many-languages extension of the SPAML semantic priming project.

## Folders

**[01-Translation](01-Translation/README.md)** — Stimuli selection, translation pipeline, and finalized word pairs for each language. Start here to understand how cue-target pairs were chosen and translated.

**[02-Stimuli](02-Stimuli/README.md)** — Per-language norming files and scripts for creating the final stimuli sets used in the experiment.

**[03-Tasks](03-Tasks/README.md)** — JATOS experiment templates and build scripts for each task, organized by study.

**[04-Ethics](04-Ethics/README.md)** — IRB application, approval, and ethics packet.

**[05-Power](05-Power/README.md)** — AIPE-based sample-size power simulations for the semanticprimeR norming variables, run against the finalized SPAML datasets.

**[06-Data](06-Data/)** — Collected data (stored externally; see folder for access details).

## License

The code and materials created for this project are released under the [MIT License](LICENSE). Third-party files in this repository, such as spelling dictionaries, published norms, word frequencies, and embeddings, keep their original licenses and terms of use, and the MIT License does not apply to them.

## Notes

**R environment**: This project uses `renv` for reproducible package management. Run `renv::restore()` after cloning to install all packages. `sylly.fr` is sourced from a custom repository (`https://undocumeantit.github.io/repos/l10n/`) and is included in the lockfile.

**Large untracked data (`RESEARCH_DATA_DIR`)**: The OpenSubtitles2024 dumps (`open_subs/<lang>/`) are too large for the repository and are kept in a shared folder outside it (currently on the external drive, `research-data/`). Copy `.Renviron.example` to `.Renviron` (gitignored), set `RESEARCH_DATA_DIR` to that folder, and restart R. `02-Stimuli/paths.R` resolves the location for `01_subs_count.rmd` and `03_diversity.rmd`; if the variable isn't set they fall back to a local `02-Stimuli/open_subs/`, as before. The folder layout and file conventions (language-code folders, UTF-8 one-line-per-row text) are in the `README.md` at the top of the data folder. The per-language Rmds in `02-Stimuli` read `lab_data/` through `data_path()`, and item and priming summaries from the SPAML v1.0.2 data (`spaml/…/output_data/`) through `spaml_output()`. To download a subtitle dump with progress output, run `Rscript download_subs.R en` from `02-Stimuli/`.

**subs2vec downloads**: The stimuli creation pipeline downloads word frequency and vector files from subs2vec. As of June 2026 these require a login and cannot be run automatically. Three languages (Japanese, Chinese Simplified, Chinese Traditional) also required hand-created vector files not available via subs2vec. See [01-Translation/README.md](01-Translation/README.md) for details.
