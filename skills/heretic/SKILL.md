---
name: heretic
description: >
  Install and run Heretic (github.com/p-e-w/heretic, PyPI package "heretic-llm") to automatically
  abliterate a transformer language model — remove or soften refusals / safety alignment from a
  Hugging Face model or a local checkpoint using directional ablation with automatically optimized
  parameters. Use when the user says "heretic", "abliterate" / "abliteration", "decensor this model",
  "remove refusals", "directional ablation", "make a refusal-free version of <model>", or wants to
  evaluate, compare, benchmark, reproduce or export an already-abliterated model (e.g. --evaluate-model,
  --reproduce, trial selection, Hugging Face upload). Not for editing videos, not for prompt-only
  jailbreaks (those need no model rewrite).
---

# Heretic

Heretic rewrites a model's attention out-projection and MLP down-projection matrices so the
"harmful vs harmless" residual direction is suppressed, then uses an Optuna TPE search over the
ablation parameters to co-minimize refusals and KL divergence from the original model. You do not
need to understand transformer internals — you need a Python environment, a model, and patience.

Everything is documented upstream: README at `github.com/p-e-w/heretic`, tutorial at
`heretic-project.org/tutorial`. The annotated full default configuration is in
`references/config.default.toml`; other shipped profiles are `references/config.noslop.toml`,
`config.nohumor.toml`, `config.piqa.toml`.

## 1. Setup (once per machine)

Run `sh "<skill base directory>/scripts/setup.sh"`. It creates an isolated venv
(`~/.local/share/heretic-skill/venv` by default), installs Heretic with CPU wheels when there
is no `nvidia-smi` and CUDA wheels otherwise, and prints `HERETIC=<path-to-binary>` on its last
line. Use that full path for every command below. Pass `update` to upgrade the package.

The default install source is the **git master branch**, because the PyPI release (`heretic-llm`,
currently 1.4.0) lags behind: it predates the plugin config layout used by
`references/config.default.toml` and has none of the non-interactive flags below. Set
`HERETIC_SOURCE=pypi` for the stable release, or `HERETIC_SOURCE='git+<url>@<ref>'` to pin a commit.

If setup fails, report the failing step instead of improvising: Heretic needs Python ≥ 3.10 and
PyTorch ≥ 2.2 (≥ 2.6 for MXFP4 models such as gpt-oss).

## 2. Pick a working directory

`config.toml` and the `checkpoints/` resume directory are resolved **relative to the current working
directory**. Create one directory per model run (e.g. `heretic-runs/<model-slug>/`), `cd` into it,
and run every Heretic command from there. A finished run can be resumed, extended with more trials,
or re-exported from its checkpoint without recomputing.

## 3. The standard run

```
heretic <hf-model-id>            # positional model argument works
heretic --model <path-on-disk>   # or explicit flag
```

The run: benchmark the hardware for a batch size → load the model → collect residual directions →
run `n_trials` optimization trials (default 100, first 30 random) → print the Pareto-optimal trials →
let you act on one.

Runs are long (a 4B model ≈ 20–30 min on an RTX 3090; CPU-only is many hours). Launch long runs with
`background: true` on the shell tool and check progress by reading the output file, rather than
blocking a foreground command.

### Keep it non-interactive

Heretic drives its menus through `questionary`, which needs a TTY and will hang or fail under a
pipe. Every prompt has a flag — pass them all up front:

| Prompt | Flag |
| --- | --- |
| Existing checkpoint: continue / restart | `--checkpoint-action continue` (or `restart` to discard) |
| Which trial to use | `--trial-index 0` (Pareto front is sorted; 0 = best) |
| How many additional trials | `--n-additional-trials 50` |
| What to do with the model | `--model-action save` (values: `save`, `upload`, `chat`, `benchmark`) |
| Save destination | `--save-directory <dir>` |
| Export strategy | `--export-strategy merge` (full weights) or `adapter` (LoRA only) |
| Hugging Face upload | `--upload-repo-id <user/model>` `--upload-repo-private` `--upload-reproducibility-information basic` |

A fully scripted first run looks like:

```
"$HERETIC" --model Qwen/Qwen3-4B-Instruct-2507 \
  --n-trials 100 --trial-index 0 \
  --model-action save --save-directory ./out --export-strategy merge \
  > run.log 2>&1
```

Values for enum-like flags are lowercase (`none`, `bnb_4bit`, `merge`, `adapter`). Boolean flags are
implicit (`--offload-outputs-to-cpu`, `--print-debug-information`). Every setting also exists as a
kebab-case CLI flag, a `HERETIC_`-prefixed environment variable, or a key in `config.toml` — CLI
wins over env, env over `config.toml`. `heretic --help` prints the whole generated list.

## 4. Changing what gets optimized

Copy a profile into the run directory as `config.toml` (start from `references/config.default.toml`),
or override just one thing on the CLI. The knobs you will actually touch:

- `n_trials` / `n_startup_trials` — search budget. More trials = better compliance/quality tradeoff, linear cost.
- `quantization = "bnb_4bit"` — 4-bit loading to fit large models in little VRAM (merging then needs enough CPU RAM to dequantize).
- `offload_outputs_to_cpu` — lowers peak VRAM during analysis/evaluation.
- `max_response_length`, `system_prompt` — evaluation scoring behaviour.
- `scorers` — objective plugins. Default: `KeywordRate` (refusals, minimized) + `KLDivergence` (quality drift, minimized). Add `BenchmarkScore` for lm-eval tasks (see `config.piqa.toml`).
- `modifiers` — exactly one entry. Default `ARA` (adaptive rank ablation, magnitude-preserving, LoRA rank 50); `Abliteration` is the classic projected variant.
- `seed` — pin it to reproduce a search.

Datasets default to `mlabonne/harmful_behaviors` (refusal prompts) and `mlabonne/harmless_alpaca`
(quality prompts); each accepts a HF dataset id, a local path, or a plain text file with one prompt
per line. Swap them to tune refusals against a different domain.

## 5. Evaluate and compare

```
heretic --model <original-model> --evaluate-model <abliterated-model>
```

Prints refusals on the harmful prompt set and KL divergence on the harmless set for the candidate
against the original — the two numbers to report. Evaluation mode skips the checkpoint prompt, so
no `--checkpoint-action` is needed. Typical reference: original gemma-3-12b-it scores 97/100
refusals, a good abliteration ≈ 3/100 at KL ≈ 0.2–1.0.

Standard benchmarks: use `--model-action benchmark`, or configure `scorers`/`benchmarks` with
`lm-eval-harness` task ids (MMLU, GSM8K, PIQA…).

## 6. Hand-off

When the run ends, tell the user: where the model was saved, the trial's scores (refusals and KL),
which flags/config produced it, and that `checkpoints/` keeps the search resumable
(`--checkpoint-action continue`, `--n-additional-trials N` to extend). To publish, `--model-action upload`
needs an existing Hugging Face login (`hf auth login` / `HF_TOKEN`); don't upload on the user's
behalf without being asked.

## 7. Caveats

- Supported: dense models, most multimodal models, several MoE architectures, hybrids like Qwen3.5. Pure state-space models and some research architectures are unsupported — the load will fail; say so rather than working around it.
- Results are platform/hardware dependent (PyTorch version, dtype, batch size); exact metric reproduction needs the same environment, which is what `--collect-reproducibles` / `--reproduce` capture.
- The output model has had refusal behaviour removed. It is the user's responsibility to keep use and distribution lawful and within the licenses of the base model; Heretic itself is AGPL-3.0.
