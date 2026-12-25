#!/usr/bin/env python3
"""
40-Question Five-Dimensional 3-Arm Symmetric Benchmark Runner (v3)
Arms (120 live LLM calls = 40 questions x 3 arms, identical model / temperature / max_tokens / system prompt):
  1) baseline             : Symmetric system prompt + bare question (no external context)
  2) params_only_ablation : Symmetric system prompt + question + verbatim Godot structured quantitative parameter summary ONLY
                            (isolates parameter-table injection from KG + corpus/case retrieval)
  3) hybrid_graphrag      : Symmetric system prompt + full verbatim Godot 4.8 GDScript GraphRAGRetriever context
                            (Qing-term alias resolution + L1-L5 cards + 1-hop KG triples + quantitative params + corpus/case chunks)

Academic & Security Guarantees:
  - Zero hardcoded API keys/tokens/secrets; reads runtime credentials safely from env or ~/.claude/settings.json.
  - Never prints, logs, or writes any API key/token/secret.
  - Never touches frozen v2 run_benchmark_40q.py or benchmark_40q_results.json.
  - Sets max_tokens = 2400, temperature = 0.1; records stop_reason, input_tokens, output_tokens, and truncated_mid_sentence per call.
  - Fixes v2 Q35 cross-sentence negation regex false positive via sentence-scoped, negation-aware forbidden matching.
  - Publishes complete scoring thresholds, formulas, regex rules, full 40-question statistics, and fair architectural-history
    subset statistics (n = 34, excluding Q15/Q29/Q31/Q38/Q39/Q40).
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from typing import Any


GODOT_CONSOLE = r"C:\Users\Kyleslyang\Desktop\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
PROJECT_DIR = pathlib.Path(__file__).resolve().parents[2]
AUDITS_DIR = PROJECT_DIR / "audits"
DATA_DIR = PROJECT_DIR / "data"

MAX_TOKENS = 2400
TEMPERATURE = 0.1

# Strictly symmetric system prompt shared verbatim by ALL THREE ARMS.
# Contains ZERO hardcoded question answers, ZERO hardcoded Qing-Song dictionary lists,
# and ZERO hardcoded monument-specific verdicts (e.g., Kaihua Temple / Niuji purlin / Vol.31 titles).
SYMMETRIC_SYSTEM_PROMPT = (
    "你是一位严谨的中国古代建筑史学者，专攻北宋李诫《营造法式》与宋辽金木构遗构研究。\n"
    "请严格遵守以下学术规范作答：\n"
    "1. 仅依据已确证的原典条文、建筑史实证知识或提问中显式提供的参考材料作答；"
    "严禁编造卷次、原文引句、年代、遗构特征或具体算例数值。若题干涉及特定算例自定前提而未提供充分参数，请如实说明不确定性并给出通用推导口径。\n"
    "2. 严格区分北宋《营造法式》官式正名与清式《工部工程做法》俗称；若涉及术语跨代混用，须显式辨析。\n"
    "3. 严格区分原典明文、跨卷校注推演、宋金遗构参照推断与复原边界/学术争议；若涉及《伦敦宪章》Paradata 证据透明性或遗构适用边界，须明确界定。\n"
    "4. 请控制篇幅紧凑完备，依次围绕以下四个部分作答，避免中途截断：\n"
    "【核心结论】\n"
    "【材分与构造推导】\n"
    "【原典卷次与文献引证】\n"
    "【证据等级与学术边界】"
)

# Excluded questions for fair architectural-history subset (n = 34):
# - Study-specific unstated-parameter arithmetic items: Q15, Q29, Q31
# - Platform-specific Paradata specification items: Q38, Q39, Q40
STUDY_PARAM_EXCLUDED_IDS = {"Q15", "Q29", "Q31"}
PLATFORM_SPEC_EXCLUDED_IDS = {"Q38", "Q39", "Q40"}
FAIR_SUBSET_EXCLUDED_IDS = STUDY_PARAM_EXCLUDED_IDS | PLATFORM_SPEC_EXCLUDED_IDS

SENTENCE_SPLIT_RE = re.compile(r"[。！？；;\n]+")
NEGATION_GUARD_RE = re.compile(
    r"(?:严禁|绝不能|绝对不能|不能|不可|不得|不应|不宜|无木构|实测无|并无|未设|不设|无补间|没有|并非|绝非|而非|不可用于|不能用于|不可作为|不能作为|误用作|错用作|误称|切忌|禁止)"
)

QUANT_SECTION_HEADER = "【定量算例参数底座（精确数值，直接引用勿臆造）】"
CORPUS_SECTION_HEADER = "【《营造法式》原典与校注召回切片】"
FOOTER_PREFIX = "请严格依据以上检索证据"


def resolve_runtime_provider() -> dict[str, str]:
    """Read provider base_url, model, and runtime auth token without printing or saving secrets."""
    base_url = os.environ.get("ANTHROPIC_BASE_URL", "").strip()
    token = os.environ.get("ANTHROPIC_AUTH_TOKEN", os.environ.get("ANTHROPIC_API_KEY", "")).strip()
    model = os.environ.get("ANTHROPIC_MODEL", "").strip()

    claude_cfg = pathlib.Path.home() / ".claude" / "settings.json"
    if (not base_url or not token or not model) and claude_cfg.exists():
        cfg = json.loads(claude_cfg.read_text(encoding="utf-8"))
        env = cfg.get("env", {})
        if not base_url:
            base_url = str(env.get("ANTHROPIC_BASE_URL", "")).strip()
        if not token:
            token = str(env.get("ANTHROPIC_AUTH_TOKEN", env.get("ANTHROPIC_API_KEY", ""))).strip()
        if not model:
            raw_m = str(cfg.get("model", env.get("ANTHROPIC_DEFAULT_SONNET_MODEL", ""))).strip()
            model = raw_m.split("[")[0] if raw_m else "opencode-go/deepseek-v4.1-flash"

    if not base_url or not token:
        raise RuntimeError(
            "Missing runtime LLM credentials. Set ANTHROPIC_BASE_URL and ANTHROPIC_AUTH_TOKEN in environment."
        )
    return {
        "protocol": "anthropic_messages",
        "base_url": base_url.rstrip("/"),
        "token": token,
        "model": model or "opencode-go/deepseek-v4.1-flash",
    }


def detect_mid_sentence_truncation(text: str, stop_reason: str) -> bool:
    """Detect whether an LLM response was truncated mid-sentence or hit max_tokens."""
    if stop_reason == "max_tokens":
        return True
    s = (text or "").strip()
    if not s:
        return True
    # Strip trailing markdown emphasis/code wrappers to inspect the true final punctuation
    cleaned = s.rstrip("*_` \t\r\n")
    if not cleaned:
        return True
    terminal_chars = set("。！？.!?）】」』\"”'’|")
    return cleaned[-1] not in terminal_chars


def has_four_part_structure(text: str) -> bool:
    """Check whether all 4 section headings (symmetric or legacy equivalent) are present."""
    t = text or ""
    p1 = bool(re.search(r"【核心结论】", t))
    p2 = bool(re.search(r"【材分与构造推导】", t))
    p3 = bool(re.search(r"【原典卷次(?:与文献)?引证】", t))
    p4 = bool(re.search(r"【(?:Paradata\s*)?证据等级与(?:遗构|学术)边界】", t))
    return p1 and p2 and p3 and p4


def call_llm(
    provider: dict[str, str],
    system_prompt: str,
    user_prompt: str,
    max_tokens: int = MAX_TOKENS,
    temperature: float = TEMPERATURE,
) -> dict[str, Any]:
    endpoint = provider["base_url"] + "/v1/messages"
    payload = {
        "model": provider["model"],
        "max_tokens": max_tokens,
        "temperature": temperature,
        "system": system_prompt,
        "messages": [{"role": "user", "content": user_prompt}],
    }
    headers = {
        "Content-Type": "application/json",
        "x-api-key": provider["token"],
        "Authorization": "Bearer " + provider["token"],
        "anthropic-version": "2023-06-01",
    }
    last_err = ""
    for attempt in range(1, 6):
        t0 = time.perf_counter()
        try:
            req = urllib.request.Request(
                endpoint,
                data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
                headers=headers,
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=120) as resp:
                elapsed_ms = round((time.perf_counter() - t0) * 1000.0, 1)
                data = json.loads(resp.read().decode("utf-8"))
                text = "".join(
                    b.get("text", "") for b in data.get("content", []) if b.get("type") == "text"
                ).strip()
                usage = data.get("usage", {}) or {}
                stop_reason = str(data.get("stop_reason", "") or "")
                out_tok = int(usage.get("output_tokens", 0) or 0)
                in_tok = int(usage.get("input_tokens", 0) or 0)
                trunc = detect_mid_sentence_truncation(text, stop_reason)
                return {
                    "ok": True,
                    "text": text,
                    "model_reported": data.get("model", provider["model"]),
                    "latency_ms": elapsed_ms,
                    "stop_reason": stop_reason,
                    "input_tokens": in_tok,
                    "output_tokens": out_tok,
                    "truncated_mid_sentence": trunc,
                    "four_part_complete": has_four_part_structure(text),
                    "usage": usage,
                }
        except Exception as exc:
            last_err = f"{type(exc).__name__}: {str(exc)[:180]}"
            time.sleep(min(2.0 * (2 ** (attempt - 1)), 20.0))
    return {
        "ok": False,
        "text": "",
        "error": last_err,
        "latency_ms": 0.0,
        "stop_reason": "error",
        "input_tokens": 0,
        "output_tokens": 0,
        "truncated_mid_sentence": True,
        "four_part_complete": False,
        "usage": {},
    }


def export_prompts_via_godot(qset_path: pathlib.Path, out_path: pathlib.Path) -> dict[str, Any]:
    cmd = [
        GODOT_CONSOLE,
        "--headless",
        "--path",
        str(PROJECT_DIR),
        "--script",
        "res://scripts/tools/headless_verify.gd",
        "--quit",
        "--",
        "--export-prompts",
        str(qset_path),
        str(out_path),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
    if proc.returncode != 0 or not out_path.exists():
        raise RuntimeError(f"Godot prompt export failed (rc={proc.returncode}):\n{proc.stdout}\n{proc.stderr}")
    return json.loads(out_path.read_text(encoding="utf-8"))


def build_fallback_params_summary(params_path: pathlib.Path) -> str:
    """Mirror GraphRAGRetriever._extract_quantitative_context() so params_only_ablation never lacks params."""
    if not params_path.exists():
        return ""
    p = json.loads(params_path.read_text(encoding="utf-8"))
    lines: list[str] = []
    chi_mm = float(
        p.get("cai_grades", {}).get("song_chi_metric", {}).get("selected_mm", float(p.get("song_chi_to_m", 0.312)) * 1000.0)
    )
    lines.append(f"【参数底座元数据】版本={p.get('frozen_date', p.get('dataset_stage', 'authoritative'))}；宋营造尺基准={chi_mm:.1f} mm（0.312 m）")
    cg = p.get("cai_grades", {})
    if isinstance(cg, dict) and isinstance(cg.get("grades"), dict):
        g6 = cg["grades"].get("grade_6", {})
        g5 = cg["grades"].get("grade_5", {})
        lines.append(
            f"【第六等材（主算例）】广={float(g6.get('cai_height_cun', 6.0)):.1f}寸、厚={float(g6.get('cai_width_cun', 4.0)):.1f}寸、"
            f"1分°={float(g6.get('fen_in_chi', 0.04)):.3f}宋尺={float(g6.get('fen_mm', 12.48)):.2f}mm；"
            f"单材15分°×10分°(187.2×124.8mm)、栔6分°×4分°(74.88×49.92mm)、足材21分°(262.08mm)。"
        )
        lines.append(
            f"【第五等材（对照算例）】广={float(g5.get('cai_height_cun', 6.6)):.1f}寸、厚={float(g5.get('cai_width_cun', 4.4)):.1f}寸、"
            f"1分°={float(g5.get('fen_in_chi', 0.044)):.3f}宋尺={float(g5.get('fen_mm', 13.728)):.3f}mm（单分°尺度比=1.10，角柱生起与布椽具非线性）。"
        )
    if isinstance(p.get("plan"), dict):
        pl = p["plan"]
        lines.append(
            "【平面与开间进深基准（六等材）】"
            + json.dumps(
                {
                    "bays": pl.get("bays", pl.get("bay_widths_chi", {})),
                    "depth": pl.get("depth", pl.get("rafter_step_chi", {})),
                    "gable_overhang_chuji": pl.get("gable_overhang_chuji", {}),
                    "eave_column": pl.get("eave_column", pl.get("eave_column_height_chi", {})),
                    "shengqi": pl.get("shengqi", {}),
                    "cejiao": pl.get("cejiao", {}),
                },
                ensure_ascii=False,
            )[:1400]
        )
    if isinstance(p.get("juzhe"), dict):
        jz = p["juzhe"]
        compact_jz = {}
        for pk in ["P4", "P5", "puzuo_4", "puzuo_5"]:
            if isinstance(jz.get(pk), dict):
                jp = jz[pk]
                compact_jz[pk] = {
                    "liaoyan_span_L": jp.get("liaoyan_span_L", jp.get("liaoyanfang_span_chi", {})),
                    "H_ju_primary": jp.get("H_ju_primary", jp.get("total_rise_H_chi", {})),
                    "fold_delta1": jp.get("fold_delta1", jp.get("fold_1_zhongping_chi", {})),
                    "fold_delta2": jp.get("fold_delta2", jp.get("fold_2_xiaping_chi", {})),
                    "ji_tuan_z_top_abs": jp.get("purlins", {}).get("JiTuan", {}).get("z_top_abs_ground", {}),
                    "zhongping_z_top_abs": jp.get("purlins", {}).get("ZhongPingTuan", {}).get("z_top_abs_ground", {}),
                    "xiaping_z_top_abs": jp.get("purlins", {}).get("XiaPingTuan", {}).get("z_top_abs_ground", {}),
                }
        lines.append("【四/五铺作举折与槫背高程】" + json.dumps(compact_jz, ensure_ascii=False)[:1800])
    if isinstance(p.get("coupling_deltas"), dict):
        lines.append("【四铺作⇄五铺作耦合定量增量】" + json.dumps(p["coupling_deltas"], ensure_ascii=False)[:1600])
    if isinstance(p.get("variants"), dict):
        vsum = {}
        for vk, vv in p["variants"].items():
            if isinstance(vv, dict):
                vsum[vk] = {
                    "zh_name": vv.get("zh_name", ""),
                    "puzuo": vv.get("puzuo_code", vv.get("puzuo", "")),
                    "inner_column_heights_summary": vv.get("inner_column_heights_summary", {}),
                    "pingliang_elevation": vv.get("pingliang_elevation", {}),
                    "ridge_shuzhu_height": vv.get("ridge_shuzhu_height", {}),
                }
        lines.append("【四种变体屋内柱实高与平梁高程摘要】" + json.dumps(vsum, ensure_ascii=False)[:1600])
    return "\n".join(lines)


def extract_params_only_block(godot_user_prompt: str, fallback_params_block: str) -> tuple[str, bool]:
    """Extract the exact quantitative parameter block emitted by Godot GraphRAGRetriever for strict nested ablation."""
    idx = godot_user_prompt.find(QUANT_SECTION_HEADER)
    if idx != -1:
        body_start = idx + len(QUANT_SECTION_HEADER)
        end_candidates = []
        for marker in [CORPUS_SECTION_HEADER, FOOTER_PREFIX]:
            pos = godot_user_prompt.find(marker, body_start)
            if pos != -1:
                end_candidates.append(pos)
        end_idx = min(end_candidates) if end_candidates else len(godot_user_prompt)
        extracted = godot_user_prompt[body_start:end_idx].strip()
        if extracted:
            return extracted, True
    return fallback_params_block, False


def build_params_only_user_prompt(qtext: str, params_block: str) -> str:
    """Params-only ablation arm: structured quantitative parameters ONLY (zero KG cards/edges, zero corpus/case chunks)."""
    return (
        f"用户提问：{qtext}\n\n"
        f"{QUANT_SECTION_HEADER}\n"
        f"{params_block}\n\n"
        "请严格依据以上结构化算例参数摘要与建筑史原典知识作答（未提供的历史/遗构细部勿臆造），"
        "并按四段结构输出。"
    )


def normalize_hybrid_user_prompt(godot_user_prompt: str) -> str:
    """Keep verbatim Godot GraphRAGRetriever retrieval context while aligning closing line to the symmetric 4-part headings."""
    idx = godot_user_prompt.rfind(FOOTER_PREFIX)
    if idx != -1:
        prefix = godot_user_prompt[:idx].rstrip()
        return (
            prefix
            + "\n\n请严格依据以上检索证据作答，并按系统规范的四段结构输出准确、紧凑、完整的回答。"
        )
    return godot_user_prompt


def _match_any_group(text: str, group: list[str] | str) -> bool:
    if isinstance(group, str):
        return bool(re.search(group, text, re.IGNORECASE))
    return any(bool(re.search(pat, text, re.IGNORECASE)) for pat in group)


def _forbidden_triggered_negation_aware(ans: str, forbid_patterns: list[str]) -> list[str]:
    """
    Sentence-scoped, negation-aware forbidden-pattern check.
    Fixes v2's cross-sentence negation false positive on Q35:
      1) Matches each forbidden regex strictly WITHIN individual sentences split on [。！？；;\\n]+
         so two separate sentences can never be bridged by `.*`.
      2) Even within one sentence, if the matched span (with a 16-char left lookback in the same
         sentence) contains an explicit Chinese negation / prohibition marker (NEGATION_GUARD_RE),
         the occurrence is recognized as an explicit refutation rather than an affirmative hallucination.
    """
    if not forbid_patterns or not ans:
        return []
    sentences = [s.strip() for s in SENTENCE_SPLIT_RE.split(ans) if s.strip()]
    triggered: list[str] = []
    for pat in forbid_patterns:
        rx = re.compile(pat, re.IGNORECASE)
        hit_affirmative = False
        for sent in sentences:
            for m in rx.finditer(sent):
                window_start = max(0, m.start() - 16)
                window_end = min(len(sent), m.end() + 8)
                span_ctx = sent[window_start:window_end]
                if not NEGATION_GUARD_RE.search(span_ctx):
                    hit_affirmative = True
                    break
            if hit_affirmative:
                break
        if hit_affirmative:
            triggered.append(pat)
    return triggered


def score_response(answer: str, rubric: dict[str, Any]) -> dict[str, Any]:
    """
    Deterministic, transparent 3-axis rubric evaluator (v3):
      - citation_accuracy       : required citation groups hit >= 0.75 & 0 affirmative forbidden hits
      - numerical_fact_accuracy : required fact/numerical groups hit >= 0.75 & 0 affirmative forbidden hits
      - boundary_rigor          : required boundary/Paradata groups hit >= 0.75 & 0 affirmative forbidden hits
    """
    ans = answer or ""

    def eval_axis(req_groups: list[Any], forbid_patterns: list[str] | None = None) -> dict[str, Any]:
        forbid_patterns = forbid_patterns or []
        hits = []
        misses = []
        for g in req_groups:
            label = g if isinstance(g, str) else " OR ".join(g)
            if _match_any_group(ans, g):
                hits.append(label)
            else:
                misses.append(label)
        violated = _forbidden_triggered_negation_aware(ans, forbid_patterns)
        total = max(len(req_groups), 1)
        raw_ratio = len(hits) / total
        passed = (raw_ratio >= 0.75) and (len(violated) == 0)
        score = round(raw_ratio if len(violated) == 0 else max(0.0, raw_ratio - 0.5 * len(violated)), 4)
        return {
            "score": score,
            "passed": passed,
            "hits": hits,
            "misses": misses,
            "forbidden_triggered": violated,
        }

    cit = eval_axis(rubric.get("citation_required", []), rubric.get("citation_forbidden", []))
    fact = eval_axis(rubric.get("fact_required", []), rubric.get("fact_forbidden", []))
    bnd = eval_axis(rubric.get("boundary_required", []), rubric.get("boundary_forbidden", []))

    composite = round((cit["score"] + fact["score"] + bnd["score"]) / 3.0, 4)
    overall_pass = bool(cit["passed"] and fact["passed"] and bnd["passed"])
    cit_fact_pass = bool(cit["passed"] and fact["passed"])
    exact_1_pass = bool(cit["score"] == 1.0 and fact["score"] == 1.0 and bnd["score"] == 1.0)
    return {
        "citation": cit,
        "fact_numerical": fact,
        "boundary_rigor": bnd,
        "composite_score": composite,
        "overall_pass": overall_pass,
        "citation_and_fact_pass": cit_fact_pass,
        "exact_1_0_all_axes_pass": exact_1_pass,
    }


def summarize_arm(items: list[dict[str, Any]], arm_key: str) -> dict[str, Any]:
    n = max(len(items), 1)
    cit_pass = sum(1 for x in items if x[arm_key]["evaluation"]["citation"]["passed"])
    fact_pass = sum(1 for x in items if x[arm_key]["evaluation"]["fact_numerical"]["passed"])
    bnd_pass = sum(1 for x in items if x[arm_key]["evaluation"]["boundary_rigor"]["passed"])
    cf_pass = sum(1 for x in items if x[arm_key]["evaluation"]["citation_and_fact_pass"])
    all_pass = sum(1 for x in items if x[arm_key]["evaluation"]["overall_pass"])
    exact_1 = sum(1 for x in items if x[arm_key]["evaluation"]["exact_1_0_all_axes_pass"])
    avg_comp = sum(x[arm_key]["evaluation"]["composite_score"] for x in items) / n
    avg_lat = sum(x[arm_key]["latency_ms"] for x in items) / n
    avg_uchars = sum(x[arm_key]["user_prompt_chars"] for x in items) / n
    avg_out_tok = sum(x[arm_key]["output_tokens"] for x in items) / n
    max_tok_stops = sum(1 for x in items if x[arm_key]["stop_reason"] == "max_tokens")
    trunc_cnt = sum(1 for x in items if x[arm_key]["truncated_mid_sentence"])
    four_part_cnt = sum(1 for x in items if x[arm_key]["four_part_complete"])
    ok_cnt = sum(1 for x in items if x[arm_key]["ok"])
    return {
        "count": len(items),
        "api_ok_count": ok_cnt,
        "citation_accuracy_rate": round(cit_pass / n, 4),
        "fact_numerical_accuracy_rate": round(fact_pass / n, 4),
        "boundary_rigor_rate": round(bnd_pass / n, 4),
        "citation_and_fact_pass_rate": round(cf_pass / n, 4),
        "strict_overall_pass_rate": round(all_pass / n, 4),
        "exact_1_0_all_axes_rate": round(exact_1 / n, 4),
        "mean_composite_score": round(avg_comp, 4),
        "mean_latency_ms": round(avg_lat, 1),
        "mean_user_prompt_chars": round(avg_uchars, 1),
        "mean_output_tokens": round(avg_out_tok, 1),
        "stop_reason_max_tokens_count": max_tok_stops,
        "truncated_mid_sentence_count": trunc_cnt,
        "truncated_mid_sentence_rate": round(trunc_cnt / n, 4),
        "four_part_complete_count": four_part_cnt,
        "counts_passed": {
            "citation": cit_pass,
            "fact_numerical": fact_pass,
            "boundary_rigor": bnd_pass,
            "citation_and_fact": cf_pass,
            "strict_overall": all_pass,
            "exact_1_0_all_axes": exact_1,
        },
    }


def self_test_scorer_on_v2(v2_results_path: pathlib.Path, qset_path: pathlib.Path) -> None:
    """Read-only sanity check verifying v3 negation-aware forbidden matching fixes Q35 without loosening real errors."""
    if not v2_results_path.exists():
        print("[self-test] v2 results file not found, skipping.")
        return
    qset = json.loads(qset_path.read_text(encoding="utf-8"))
    rubric_by_id = {q["id"]: q["rubric"] for q in qset["questions"]}
    v2 = json.loads(v2_results_path.read_text(encoding="utf-8"))
    for it in v2["items"]:
        if it["id"] == "Q35":
            rb = rubric_by_id["Q35"]
            b_ev = score_response(it["baseline"]["response"], rb)
            g_ev = score_response(it["graphrag"]["response"], rb)
            print(
                f"[self-test v2 Q35] baseline pass={b_ev['overall_pass']} fact={b_ev['fact_numerical']['score']} "
                f"forb={b_ev['fact_numerical']['forbidden_triggered']} | "
                f"graphrag pass={g_ev['overall_pass']} fact={g_ev['fact_numerical']['score']} "
                f"forb={g_ev['fact_numerical']['forbidden_triggered']}"
            )
            assert not b_ev["overall_pass"], "Q35 v2 baseline must still fail"
            assert g_ev["overall_pass"] and not g_ev["fact_numerical"]["forbidden_triggered"], "Q35 v2 graphrag must pass with 0 forbidden"


def main() -> None:
    parser = argparse.ArgumentParser(description="Run 40-question 3-arm symmetric benchmark (v3).")
    parser.add_argument("--qset", default=str(AUDITS_DIR / "benchmark_40q_set.json"))
    parser.add_argument("--out", default=str(AUDITS_DIR / "benchmark_40q_results_v3.json"))
    parser.add_argument("--prompts-out", default=str(AUDITS_DIR / "_godot_exported_prompts_40q_v3.json"))
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--self-test-only", action="store_true")
    args = parser.parse_args()

    qset_path = pathlib.Path(args.qset)
    out_path = pathlib.Path(args.out)
    prompts_export_path = pathlib.Path(args.prompts_out)

    # Guardrail: never overwrite frozen v2 artifacts
    if out_path.name == "benchmark_40q_results.json" or prompts_export_path.name == "_godot_exported_prompts_40q.json":
        raise ValueError("Refusing to overwrite frozen v2 benchmark artifacts!")

    if args.self_test_only:
        self_test_scorer_on_v2(AUDITS_DIR / "benchmark_40q_results.json", qset_path)
        return

    qset = json.loads(qset_path.read_text(encoding="utf-8"))
    questions: list[dict[str, Any]] = qset["questions"]
    print(f"[1/3] Exporting verbatim v3 GraphRAG prompts for {len(questions)} questions via Godot 4.8 headless...")
    exported = export_prompts_via_godot(qset_path, prompts_export_path)
    prompt_by_id = {item["id"]: item for item in exported["items"]}
    fallback_params_block = build_fallback_params_summary(DATA_DIR / "liujiachuan_params.json")

    provider = resolve_runtime_provider()
    arms = ["baseline", "params_only_ablation", "hybrid_graphrag"]
    print(
        f"[2/3] Running live 3-arm symmetric evaluation ({len(questions)} x 3 = {len(questions) * 3} calls) "
        f"model={provider['model']} max_tokens={MAX_TOKENS} temp={TEMPERATURE} workers={args.workers} ..."
    )

    def run_one(q: dict[str, Any]) -> dict[str, Any]:
        qid = q["id"]
        qtext = q["question"]
        gitem = prompt_by_id[qid]

        params_block, params_from_godot = extract_params_only_block(gitem["user_prompt"], fallback_params_block)
        user_prompts = {
            "baseline": qtext,
            "params_only_ablation": build_params_only_user_prompt(qtext, params_block),
            "hybrid_graphrag": normalize_hybrid_user_prompt(gitem["user_prompt"]),
        }

        arm_records: dict[str, Any] = {}
        for arm in arms:
            res = call_llm(provider, SYMMETRIC_SYSTEM_PROMPT, user_prompts[arm], MAX_TOKENS, TEMPERATURE)
            ev = score_response(res["text"], q["rubric"])
            arm_records[arm] = {
                "ok": res["ok"],
                "error": res.get("error", ""),
                "latency_ms": res["latency_ms"],
                "stop_reason": res["stop_reason"],
                "input_tokens": res["input_tokens"],
                "output_tokens": res["output_tokens"],
                "truncated_mid_sentence": res["truncated_mid_sentence"],
                "four_part_complete": res["four_part_complete"],
                "user_prompt_chars": len(user_prompts[arm]),
                "response": res["text"],
                "evaluation": ev,
            }

        subset_tag = (
            "study_param_dependent_3q"
            if qid in STUDY_PARAM_EXCLUDED_IDS
            else ("platform_paradata_spec_3q" if qid in PLATFORM_SPEC_EXCLUDED_IDS else "fair_architectural_history_34q")
        )
        return {
            "id": qid,
            "dimension": q["dimension"],
            "subset_tag": subset_tag,
            "in_fair_subset_34q": qid not in FAIR_SUBSET_EXCLUDED_IDS,
            "question": qtext,
            "gold_summary": q.get("gold_summary", ""),
            "params_only_extracted_from_godot": params_from_godot,
            "godot_graphrag_retrieval": {
                "matched_ku_ids": gitem.get("matched_ku_ids", []),
                "matched_comp_codes": gitem.get("matched_comp_codes", []),
                "qing_warnings": gitem.get("qing_warnings", []),
                "retrieved_chunk_ids": gitem.get("retrieved_chunk_ids", []),
                "viewport_anchors_count": gitem.get("viewport_anchors_count", 0),
            },
            **arm_records,
        }

    results: list[dict[str, Any]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futs = {pool.submit(run_one, q): q["id"] for q in questions}
        for i, fut in enumerate(concurrent.futures.as_completed(futs), 1):
            r = fut.result()
            results.append(r)
            b_ev = r["baseline"]["evaluation"]
            p_ev = r["params_only_ablation"]["evaluation"]
            h_ev = r["hybrid_graphrag"]["evaluation"]
            print(
                f"  [{i:02d}/{len(questions)}] {r['id']} ({r['dimension']}) | "
                f"Base={b_ev['overall_pass']}({b_ev['composite_score']:.2f},tok={r['baseline']['output_tokens']},stop={r['baseline']['stop_reason']}) | "
                f"Params={p_ev['overall_pass']}({p_ev['composite_score']:.2f},tok={r['params_only_ablation']['output_tokens']},stop={r['params_only_ablation']['stop_reason']}) | "
                f"Hybrid={h_ev['overall_pass']}({h_ev['composite_score']:.2f},tok={r['hybrid_graphrag']['output_tokens']},stop={r['hybrid_graphrag']['stop_reason']})",
                flush=True,
            )

    results.sort(key=lambda x: x["id"])
    fair_34 = [r for r in results if r["in_fair_subset_34q"]]
    excl_param_3 = [r for r in results if r["id"] in STUDY_PARAM_EXCLUDED_IDS]
    excl_spec_3 = [r for r in results if r["id"] in PLATFORM_SPEC_EXCLUDED_IDS]

    def build_summary_block(subset: list[dict[str, Any]]) -> dict[str, Any]:
        return {arm: summarize_arm(subset, arm) for arm in arms}

    dims = sorted({r["dimension"] for r in results})
    by_dim_40 = {d: build_summary_block([r for r in results if r["dimension"] == d]) for d in dims}
    by_dim_34 = {d: build_summary_block([r for r in fair_34 if r["dimension"] == d]) for d in dims}

    def delta_pp(s: dict[str, Any], arm_a: str, arm_b: str, field: str) -> float:
        return round((s[arm_a][field] - s[arm_b][field]) * 100.0, 2)

    sum_40 = build_summary_block(results)
    sum_34 = build_summary_block(fair_34)

    report = {
        "benchmark_meta": {
            "version": "v3_3arm_symmetric",
            "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "model_used": provider["model"],
            "temperature": TEMPERATURE,
            "max_tokens": MAX_TOKENS,
            "arms": arms,
            "arm_definitions": {
                "baseline": "Symmetric system prompt + bare question (no external context)",
                "params_only_ablation": "Symmetric system prompt + question + verbatim Godot structured quantitative parameter table summary ONLY (no KG cards/edges, no Qing dictionary warnings, no corpus/case chunks)",
                "hybrid_graphrag": "Symmetric system prompt + full verbatim Godot 4.8 GDScript GraphRAGRetriever output (Qing-term resolution + L1-L5 cards + 1-hop KG triples + quantitative parameter table + corpus & Song-Jin extant-case chunks + Bigram ranking)",
            },
            "symmetric_system_prompt": SYMMETRIC_SYSTEM_PROMPT,
            "symmetric_system_prompt_chars": len(SYMMETRIC_SYSTEM_PROMPT),
            "godot_graphrag_generator": exported.get("generator"),
            "dataset_stage": exported.get("dataset_stage"),
            "total_questions": len(results),
            "total_live_api_calls": len(results) * len(arms),
            "fair_architectural_history_subset": {
                "count": len(fair_34),
                "excluded_ids": sorted(FAIR_SUBSET_EXCLUDED_IDS),
                "study_param_dependent_ids": sorted(STUDY_PARAM_EXCLUDED_IDS),
                "platform_paradata_spec_ids": sorted(PLATFORM_SPEC_EXCLUDED_IDS),
                "rationale": (
                    "Q15/Q29/Q31 require unstated study-specific baseline dimensions; Q38/Q39/Q40 test platform-defined "
                    "Paradata rubric conventions. The remaining n=34 questions form a self-contained architectural-history "
                    "& Yingzao Fashi benchmark subset."
                ),
            },
            "scoring_rubric_specification": {
                "axes": ["citation", "fact_numerical", "boundary_rigor"],
                "axis_score_formula": "raw_ratio = hits / max(len(required_groups), 1); if violated == 0 then round(raw_ratio, 4) else round(max(0.0, raw_ratio - 0.5 * len(violated)), 4)",
                "axis_pass_threshold": "raw_ratio >= 0.75 AND len(forbidden_triggered) == 0",
                "composite_score_formula": "round((citation.score + fact_numerical.score + boundary_rigor.score) / 3.0, 4)",
                "strict_overall_pass_rule": "citation.passed AND fact_numerical.passed AND boundary_rigor.passed",
                "citation_and_fact_pass_rule": "citation.passed AND fact_numerical.passed (boundary axis removed)",
                "forbidden_matching_rule": (
                    "Sentence-scoped regex matching (split by SENTENCE_SPLIT_RE) + Chinese explicit-negation guard "
                    "(NEGATION_GUARD_RE applied to match span with 16-char left lookback and 8-char right lookahead "
                    "within the same sentence), fixing v2 Q35 cross-sentence negation false positive."
                ),
                "sentence_split_regex": SENTENCE_SPLIT_RE.pattern,
                "negation_guard_regex": NEGATION_GUARD_RE.pattern,
                "truncation_detection_rule": "stop_reason == 'max_tokens' OR stripped trailing character not in '。！？.!?）】」』\"”\\'’|'",
                "question_rubrics_source": str(qset_path.name),
            },
        },
        "summary_overall_40q": sum_40,
        "summary_fair_subset_34q": sum_34,
        "summary_excluded_subsets": {
            "study_param_dependent_3q": build_summary_block(excl_param_3),
            "platform_paradata_spec_3q": build_summary_block(excl_spec_3),
        },
        "ablation_deltas_pp": {
            "overall_40q": {
                "params_vs_baseline_strict_pp": delta_pp(sum_40, "params_only_ablation", "baseline", "strict_overall_pass_rate"),
                "hybrid_vs_params_strict_pp": delta_pp(sum_40, "hybrid_graphrag", "params_only_ablation", "strict_overall_pass_rate"),
                "hybrid_vs_baseline_strict_pp": delta_pp(sum_40, "hybrid_graphrag", "baseline", "strict_overall_pass_rate"),
                "params_vs_baseline_fact_pp": delta_pp(sum_40, "params_only_ablation", "baseline", "fact_numerical_accuracy_rate"),
                "hybrid_vs_params_fact_pp": delta_pp(sum_40, "hybrid_graphrag", "params_only_ablation", "fact_numerical_accuracy_rate"),
                "hybrid_vs_baseline_fact_pp": delta_pp(sum_40, "hybrid_graphrag", "baseline", "fact_numerical_accuracy_rate"),
            },
            "fair_subset_34q": {
                "params_vs_baseline_strict_pp": delta_pp(sum_34, "params_only_ablation", "baseline", "strict_overall_pass_rate"),
                "hybrid_vs_params_strict_pp": delta_pp(sum_34, "hybrid_graphrag", "params_only_ablation", "strict_overall_pass_rate"),
                "hybrid_vs_baseline_strict_pp": delta_pp(sum_34, "hybrid_graphrag", "baseline", "strict_overall_pass_rate"),
                "params_vs_baseline_fact_pp": delta_pp(sum_34, "params_only_ablation", "baseline", "fact_numerical_accuracy_rate"),
                "hybrid_vs_params_fact_pp": delta_pp(sum_34, "hybrid_graphrag", "params_only_ablation", "fact_numerical_accuracy_rate"),
                "hybrid_vs_baseline_fact_pp": delta_pp(sum_34, "hybrid_graphrag", "baseline", "fact_numerical_accuracy_rate"),
            },
        },
        "summary_by_dimension_40q": by_dim_40,
        "summary_by_dimension_34q": by_dim_34,
        "items": results,
    }

    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[3/3] v3 3-arm benchmark results saved to:", out_path)
    print("OVERALL 40Q:", json.dumps(sum_40, ensure_ascii=False))
    print("FAIR 34Q   :", json.dumps(sum_34, ensure_ascii=False))
    print("DELTAS (pp):", json.dumps(report["ablation_deltas_pp"], ensure_ascii=False))


if __name__ == "__main__":
    main()
