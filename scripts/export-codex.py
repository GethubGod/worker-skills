#!/usr/bin/env python3
"""Build a Codex-clean copy of this marketplace under build/codex/.

Only needed for the standalone ~/.codex/skills/ route. The plugin marketplace
route in the README is simpler and is verified working: Codex reads this repo's
.claude-plugin manifests directly from GitHub, tolerates the
`disable-model-invocation` frontmatter key, and honors
`policy.allow_implicit_invocation` in agents/openai.yaml.

Use this script when you want skills as loose directories rather than a plugin.
It strips frontmatter Codex does not use, and rewrites `pstack-picks:foo`
namespace references to bare `foo`, since the standalone route has no namespace.

This script never touches the source tree. It writes a transformed copy to
build/codex/ that you register with:

    codex plugin marketplace add <repo>/build/codex
    codex plugin add pstack-picks@worker-skills
    codex plugin add pocock-picks@worker-skills

Usage:
    scripts/export-codex.py            # export, skipping Codex-blocked skills
    scripts/export-codex.py --all      # export everything, even blocked skills
    scripts/export-codex.py --check    # print what would happen, write nothing
"""

from __future__ import annotations

import json
import re
import shutil
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "codex"
PACKS = ["pstack-picks", "pocock-picks"]
NAMESPACE_RE = re.compile(r"\b(?:pstack-picks|pocock-picks):")
TEXT_SUFFIXES = {".md", ".sh", ".yaml", ".yml", ".html", ".txt", ".json", ".mdc"}
ALLOWED_FRONTMATTER = {"name", "description", "license", "allowed-tools", "metadata"}

# Skills that cannot work in Codex regardless of frontmatter. Reasons are in
# docs/COMPATIBILITY.md section 4. Included only with --all.
CODEX_BLOCKED = {
    "git-guardrails-claude-code": "writes a PreToolUse hook into .claude/settings.json",
    "recall": "reads ~/.claude/projects transcripts; Codex history lives in ~/.codex/sessions",
    "session-pickup": "reads ~/.claude/projects transcripts",
    "show-me-your-work": "cross-model reviewer step reads Claude transcripts",
    "automate-me": "mines ~/.claude/projects transcripts",
    "reflect": "reviews the active Claude transcript",
    "interrogate": "needs a second model family; Codex spawn_agent is OpenAI-only",
}

FRONTMATTER_RE = re.compile(r"\A---\n(.*?)\n---\n", re.S)


def split_frontmatter(text: str) -> tuple[dict[str, str], str, str]:
    """Return (ordered key->raw-line map, raw frontmatter, body)."""
    m = FRONTMATTER_RE.match(text)
    if not m:
        return {}, "", text
    raw = m.group(1)
    keys: dict[str, str] = {}
    current = None
    for line in raw.splitlines():
        if line and not line[0].isspace() and ":" in line:
            current = line.split(":", 1)[0].strip()
            keys[current] = line
        elif current is not None:
            keys[current] += "\n" + line
    return keys, raw, text[m.end():]


def clean_skill_md(text: str) -> tuple[str, bool, list[str]]:
    """Strip disallowed frontmatter keys. Returns (new_text, was_dmi, dropped_keys)."""
    keys, raw, body = split_frontmatter(text)
    if not keys:
        return text, False, []
    was_dmi = bool(re.search(r"^\s*true\s*$", keys.get("disable-model-invocation", "").split(":", 1)[-1]))
    kept = [v for k, v in keys.items() if k in ALLOWED_FRONTMATTER]
    dropped = [k for k in keys if k not in ALLOWED_FRONTMATTER]
    new_fm = "---\n" + "\n".join(kept) + "\n---\n"
    return new_fm + body, was_dmi, dropped


def ensure_openai_yaml(skill_dir: Path, name: str, description: str, dmi: bool) -> None:
    """Codex reads agents/openai.yaml. Encode DMI as its own policy flag."""
    agents = skill_dir / "agents"
    agents.mkdir(exist_ok=True)
    path = agents / "openai.yaml"
    if path.exists():
        content = path.read_text()
        if dmi and "allow_implicit_invocation" not in content:
            content = content.rstrip("\n") + "\npolicy:\n  allow_implicit_invocation: false\n"
            path.write_text(content)
        return
    short = description.strip().strip('"').split(". ")[0][:80]
    display = name.replace("-", " ").title()
    lines = [
        "interface:",
        f'  display_name: "{display}"',
        f'  short_description: "{short}"',
    ]
    if dmi:
        lines += ["policy:", "  allow_implicit_invocation: false"]
    path.write_text("\n".join(lines) + "\n")


def strip_namespaces(path: Path) -> int:
    if path.suffix not in TEXT_SUFFIXES:
        return 0
    text = path.read_text(errors="replace")
    new, n = NAMESPACE_RE.subn("", text)
    if n:
        path.write_text(new)
    return n


def main() -> int:
    include_all = "--all" in sys.argv
    check_only = "--check" in sys.argv
    stamp = time.strftime("%Y%m%d%H%M%S")

    if not check_only:
        if OUT.exists():
            shutil.rmtree(OUT)
        OUT.mkdir(parents=True)

    report: list[str] = []
    exported = 0
    skipped = 0

    for pack in PACKS:
        src_pack = ROOT / "plugins" / pack
        if not src_pack.is_dir():
            report.append(f"skip pack {pack}: not present")
            continue
        dst_pack = OUT / "plugins" / pack
        if not check_only:
            (dst_pack / ".claude-plugin").mkdir(parents=True)
            manifest = json.loads((src_pack / ".claude-plugin" / "plugin.json").read_text())
            manifest["version"] = f"{manifest.get('version', '0.1.0')}+codex.{stamp}"
            (dst_pack / ".claude-plugin" / "plugin.json").write_text(json.dumps(manifest, indent=2) + "\n")

        for skill_dir in sorted((src_pack / "skills").iterdir()):
            if not (skill_dir / "SKILL.md").is_file():
                continue
            name = skill_dir.name
            if name in CODEX_BLOCKED and not include_all:
                report.append(f"  - {pack}/{name}: SKIPPED ({CODEX_BLOCKED[name]})")
                skipped += 1
                continue
            text = (skill_dir / "SKILL.md").read_text()
            cleaned, dmi, dropped = clean_skill_md(text)
            keys, _, _ = split_frontmatter(text)
            desc = keys.get("description", "description:").split(":", 1)[1]
            note = []
            if dropped:
                note.append(f"dropped {','.join(dropped)}")
            if dmi:
                note.append("DMI -> openai.yaml policy")
            if check_only:
                report.append(f"  - {pack}/{name}: {'; '.join(note) or 'unchanged'}")
                exported += 1
                continue
            dst = dst_pack / "skills" / name
            shutil.copytree(skill_dir, dst)
            (dst / "SKILL.md").write_text(cleaned)
            ensure_openai_yaml(dst, name, desc, dmi)
            replaced = sum(strip_namespaces(p) for p in dst.rglob("*") if p.is_file())
            if replaced:
                note.append(f"{replaced} namespace refs stripped")
            report.append(f"  - {pack}/{name}: {'; '.join(note) or 'unchanged'}")
            exported += 1

    if not check_only:
        (OUT / ".claude-plugin").mkdir(exist_ok=True)
        mp = json.loads((ROOT / ".claude-plugin" / "marketplace.json").read_text())
        mp["metadata"]["version"] = f"{mp['metadata'].get('version', '0.1.0')}+codex.{stamp}"
        (OUT / ".claude-plugin" / "marketplace.json").write_text(json.dumps(mp, indent=2) + "\n")

    print(("CHECK ONLY\n" if check_only else f"exported to {OUT}\n") + "\n".join(report))
    print(f"\n{exported} exported, {skipped} skipped" + ("" if include_all else " (use --all to include)"))
    if not check_only:
        print("\nnext:\n  codex plugin marketplace add " + str(OUT) + "\n  codex plugin add pstack-picks@worker-skills\n  codex plugin add pocock-picks@worker-skills\n  then start a new Codex thread")
    return 0


if __name__ == "__main__":
    sys.exit(main())
