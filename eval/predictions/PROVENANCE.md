# Prediction provenance

One row per prediction file. A pass without a row here is not evidence.
`input sha256` is the value printed by `python3 eval/build_input.py` for the
input the pass was given; `unrecorded` marks passes captured before this
register existed (2026-12-21) — their input cannot be reconstructed exactly.
Dates and models of those rows are copied from `eval/BASELINE.md` (run history
and cross-model section); nothing else is known about them.

| File | Date | Model / harness | Input sha256 | Role |
|---|---|---|---|---|
| `pred_a.tsv` `pred_b.tsv` `pred_c.tsv` | 2026-09-18 | in-family (Qwen-based) agent passes, closed book | unrecorded | superseded: predate the patterns-behavioral description change |
| `pred_d.tsv` `pred_e.tsv` `pred_f.tsv` | 2026-09-18 | in-family (Qwen-based) agent passes, closed book | unrecorded | canonical baseline (`baseline_passes` in `BASELINE.md`) |
| `pred_g.tsv` `pred_h.tsv` `pred_i.tsv` | 2026-09-18 | DeepSeek-V4-Flash, headless, closed book | unrecorded | cross-model spot-check; byte-identical, one effective pass |
