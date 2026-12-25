#!/usr/bin/env python3
"""
40-Question Five-Dimensional Objective Benchmark Runner (Baseline LLM vs Godot 4.8 Built-in GraphRAG)
Strictly adheres to academic reproducibility & credential safety:
- Never hardcodes, logs, or writes any API key/token/secret.
- Invokes Godot 4.8.stable headless (`headless_verify.gd --export-prompts`) so the GraphRAG
  prompts are generated verbatim by Godot's in-process GDScript GraphRAGRetriever & GraphRAGAgent.
- Executes BOTH Baseline LLM and Godot GraphRAG LLM against the IDENTICAL model & temperature.
- Evaluates both responses with the transparent, deterministic rubric embedded in benchmark_40q_set.json.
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

BASELINE_SYSTEM_PROMPT = (
    "你是一位中国古代建筑史学者，请依据北宋李诫《营造法式》及宋辽金木构遗构知识，"
    "严谨、准确地回答以下关于六架椽屋厅堂大木作的问题。"
    "请明确给出结论、材分/构造推导、原典卷次引证与复原依据/争议说明。"
)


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


def call_llm(provider: dict[str, str], system_prompt: str, user_prompt: str, max_tokens: int = 1200) -> dict[str, Any]:
    endpoint = provider["base_url"] + "/v1/messages"
    payload = {
        "model": provider["model"],
        "max_tokens": max_tokens,
        "temperature": 0.1,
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
    for attempt in range(1, 4):
        t0 = time.perf_counter()
        try:
            req = urllib.request.Request(
                endpoint,
                data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
                headers=headers,
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=60) as resp:
                elapsed_ms = round((time.perf_counter() - t0) * 1000.0, 1)
                data = json.loads(resp.read().decode("utf-8"))
                text = "".join(
                    b.get("text", "") for b in data.get("content", []) if b.get("type") == "text"
                ).strip()
                return {
                    "ok": True,
                    "text": text,
                    "model_reported": data.get("model", provider["model"]),
                    "latency_ms": elapsed_ms,
                    "usage": data.get("usage", {}),
                }
        except Exception as exc:
            last_err = f"{type(exc).__name__}: {str(exc)[:180]}"
            time.sleep(1.5 * attempt)
    return {"ok": False, "text": "", "error": last_err, "latency_ms": 0.0}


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
    proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
    if proc.returncode != 0 or not out_path.exists():
        raise RuntimeError(f"Godot prompt export failed (rc={proc.returncode}):\n{proc.stdout}\n{proc.stderr}")
    return json.loads(out_path.read_text(encoding="utf-8"))


def _match_any_group(text: str, group: list[str] | str) -> bool:
    if isinstance(group, str):
        return bool(re.search(group, text, re.IGNORECASE))
    return any(bool(re.search(pat, text, re.IGNORECASE)) for pat in group)


def score_response(answer: str, rubric: dict[str, Any]) -> dict[str, Any]:
    """
    Deterministic, transparent 3-axis rubric evaluator:
    1) citation_accuracy: required citation groups hit & zero forbidden citation hallucinations
    2) numerical_fact_accuracy: required numerical/structural fact groups hit & zero forbidden traps
    3) boundary_rigor: required Paradata / scholarly boundary distinctions present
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
        violated = [p for p in forbid_patterns if re.search(p, ans, re.IGNORECASE)]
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
    return {
        "citation": cit,
        "fact_numerical": fact,
        "boundary_rigor": bnd,
        "composite_score": composite,
        "overall_pass": overall_pass,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Run 40-question Godot GraphRAG vs Baseline LLM benchmark.")
    parser.add_argument("--qset", default=str(AUDITS_DIR / "benchmark_40q_set.json"))
    parser.add_argument("--out", default=str(AUDITS_DIR / "benchmark_40q_results.json"))
    parser.add_argument("--workers", type=int, default=4)
    args = parser.parse_args()

    qset_path = pathlib.Path(args.qset)
    out_path = pathlib.Path(args.out)
    prompts_export_path = AUDITS_DIR / "_godot_exported_prompts_40q.json"

    qset = json.loads(qset_path.read_text(encoding="utf-8"))
    questions: list[dict[str, Any]] = qset["questions"]
    print(f"[1/3] Exporting verbatim GraphRAG prompts for {len(questions)} questions via Godot 4.8 headless...")
    exported = export_prompts_via_godot(qset_path, prompts_export_path)
    prompt_by_id = {item["id"]: item for item in exported["items"]}

    provider = resolve_runtime_provider()
    print(f"[2/3] Running live evaluation ({len(questions)} x 2 = {len(questions)*2} calls) on model: {provider['model']} ...")

    def run_one(q: dict[str, Any]) -> dict[str, Any]:
        qid = q["id"]
        qtext = q["question"]
        gitem = prompt_by_id[qid]

        base_res = call_llm(provider, BASELINE_SYSTEM_PROMPT, qtext)
        grag_res = call_llm(provider, gitem["system_prompt"], gitem["user_prompt"])

        base_eval = score_response(base_res["text"], q["rubric"])
        grag_eval = score_response(grag_res["text"], q["rubric"])

        return {
            "id": qid,
            "dimension": q["dimension"],
            "question": qtext,
            "gold_summary": q.get("gold_summary", ""),
            "godot_graphrag_retrieval": {
                "matched_ku_ids": gitem.get("matched_ku_ids", []),
                "matched_comp_codes": gitem.get("matched_comp_codes", []),
                "qing_warnings": gitem.get("qing_warnings", []),
                "retrieved_chunk_ids": gitem.get("retrieved_chunk_ids", []),
                "viewport_anchors_count": gitem.get("viewport_anchors_count", 0),
            },
            "baseline": {
                "ok": base_res["ok"],
                "latency_ms": base_res["latency_ms"],
                "response": base_res["text"],
                "evaluation": base_eval,
            },
            "graphrag": {
                "ok": grag_res["ok"],
                "latency_ms": grag_res["latency_ms"],
                "response": grag_res["text"],
                "evaluation": grag_eval,
            },
        }

    results: list[dict[str, Any]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futs = {pool.submit(run_one, q): q["id"] for q in questions}
        for i, fut in enumerate(concurrent.futures.as_completed(futs), 1):
            r = fut.result()
            results.append(r)
            b_ok = r["baseline"]["evaluation"]["overall_pass"]
            g_ok = r["graphrag"]["evaluation"]["overall_pass"]
            print(f"  [{i:02d}/{len(questions)}] {r['id']} ({r['dimension']}) | Baseline pass={b_ok} ({r['baseline']['evaluation']['composite_score']:.2f}) | GraphRAG pass={g_ok} ({r['graphrag']['evaluation']['composite_score']:.2f})")

    results.sort(key=lambda x: x["id"])

    def summarize(items: list[dict[str, Any]], key: str) -> dict[str, Any]:
        n = max(len(items), 1)
        cit_pass = sum(1 for x in items if x[key]["evaluation"]["citation"]["passed"])
        fact_pass = sum(1 for x in items if x[key]["evaluation"]["fact_numerical"]["passed"])
        bnd_pass = sum(1 for x in items if x[key]["evaluation"]["boundary_rigor"]["passed"])
        all_pass = sum(1 for x in items if x[key]["evaluation"]["overall_pass"])
        avg_comp = sum(x[key]["evaluation"]["composite_score"] for x in items) / n
        avg_lat = sum(x[key]["latency_ms"] for x in items) / n
        return {
            "count": len(items),
            "citation_accuracy_rate": round(cit_pass / n, 4),
            "fact_numerical_accuracy_rate": round(fact_pass / n, 4),
            "boundary_rigor_rate": round(bnd_pass / n, 4),
            "strict_overall_pass_rate": round(all_pass / n, 4),
            "mean_composite_score": round(avg_comp, 4),
            "mean_latency_ms": round(avg_lat, 1),
            "counts_passed": {
                "citation": cit_pass,
                "fact_numerical": fact_pass,
                "boundary_rigor": bnd_pass,
                "strict_overall": all_pass,
            },
        }

    dims = sorted({r["dimension"] for r in results})
    by_dim = {}
    for d in dims:
        sub = [r for r in results if r["dimension"] == d]
        by_dim[d] = {
            "baseline": summarize(sub, "baseline"),
            "graphrag": summarize(sub, "graphrag"),
        }

    report = {
        "benchmark_meta": {
            "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "model_used": provider["model"],
            "temperature": 0.1,
            "godot_graphrag_generator": exported.get("generator"),
            "dataset_stage": exported.get("dataset_stage"),
            "total_questions": len(results),
            "evaluation_protocol": "Identical model & temperature; verbatim Godot 4.8 GDScript GraphRAG prompt vs no-context Baseline LLM; deterministic 3-axis rubric.",
        },
        "summary_overall": {
            "baseline": summarize(results, "baseline"),
            "graphrag": summarize(results, "graphrag"),
        },
        "summary_by_dimension": by_dim,
        "items": results,
    }
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    # Clean up temporary exported prompts file only if desired? Keep it for verifier reproducibility!
    print("[3/3] Benchmark results saved to:", out_path)
    print("OVERALL BASELINE:", json.dumps(report["summary_overall"]["baseline"], ensure_ascii=False))
    print("OVERALL GRAPHRAG:", json.dumps(report["summary_overall"]["graphrag"], ensure_ascii=False))


if __name__ == "__main__":
    main()
