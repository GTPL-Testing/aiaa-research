"""
YAML configuration loader that uses PyYAML (`yaml.safe_load`) when available,
with a zero-dependency fallback parser for standard block/inline YAML configs.
"""

from __future__ import annotations

import ast
from typing import Any, Dict, List, Tuple


def _parse_scalar(val_str: str) -> Any:
    s = val_str.strip()
    if not s:
        return ""
    if s.lower() == "true":
        return True
    if s.lower() == "false":
        return False
    if s.lower() in ("null", "none", "~"):
        return None
    if s.startswith("{") and s.endswith("}"):
        inner = s[1:-1].strip()
        if not inner:
            return {}
        out: Dict[str, Any] = {}
        # Split top-level comma-separated key: val pairs
        depth = 0
        in_str = False
        parts: List[str] = []
        curr: List[str] = []
        for ch in inner:
            if ch in ('"', "'"):
                in_str = not in_str
            elif not in_str:
                if ch in ("[", "{"):
                    depth += 1
                elif ch in ("]", "}"):
                    depth -= 1
                elif ch == "," and depth == 0:
                    parts.append("".join(curr).strip())
                    curr = []
                    continue
            curr.append(ch)
        if curr:
            parts.append("".join(curr).strip())
        for p in parts:
            if ":" in p:
                k, v = p.split(":", 1)
                out[k.strip().strip('"').strip("'")] = _parse_scalar(v)
        return out
    if s.startswith("[") and s.endswith("]"):
        try:
            return ast.literal_eval(s)
        except Exception:
            inner = s[1:-1].strip()
            if not inner:
                return []
            return [_parse_scalar(x) for x in inner.split(",")]
    if (s.startswith('"') and s.endswith('"')) or (s.startswith("'") and s.endswith("'")):
        return s[1:-1]
    try:
        if "." in s or "e" in s.lower():
            return float(s)
        return int(s)
    except ValueError:
        return s


def _strip_comment(line: str) -> str:
    in_quote = False
    quote_char = ""
    for i, ch in enumerate(line):
        if ch in ('"', "'"):
            if not in_quote:
                in_quote = True
                quote_char = ch
            elif quote_char == ch:
                in_quote = False
        elif ch == "#" and not in_quote:
            return line[:i]
    return line


def _fallback_parse_yaml(text: str) -> Dict[str, Any]:
    lines: List[Tuple[int, str]] = []
    for raw_line in text.splitlines():
        cleaned = _strip_comment(raw_line).rstrip()
        if not cleaned.strip():
            continue
        indent = len(cleaned) - len(cleaned.lstrip(" "))
        lines.append((indent, cleaned.strip()))

    def parse_block(idx: int, base_indent: int) -> Tuple[Any, int]:
        if idx >= len(lines):
            return {}, idx
        is_list = lines[idx][1].startswith("- ") or lines[idx][1] == "-"
        if is_list:
            arr: List[Any] = []
            while idx < len(lines):
                ind, content = lines[idx]
                if ind < base_indent or not (content.startswith("- ") or content == "-"):
                    break
                rest = content[1:].strip()
                idx += 1
                if not rest:
                    if idx < len(lines) and lines[idx][0] > ind:
                        sub, idx = parse_block(idx, lines[idx][0])
                        arr.append(sub)
                    else:
                        arr.append(None)
                elif ":" in rest and not (rest.startswith("{") or rest.startswith("[")):
                    k, v = rest.split(":", 1)
                    item_dict: Dict[str, Any] = {}
                    v_str = v.strip()
                    if v_str:
                        item_dict[k.strip()] = _parse_scalar(v_str)
                    else:
                        if idx < len(lines) and lines[idx][0] > ind:
                            sub, idx = parse_block(idx, lines[idx][0])
                            item_dict[k.strip()] = sub
                    while idx < len(lines) and lines[idx][0] > ind and not lines[idx][1].startswith("-"):
                        sub_ind, sub_content = lines[idx]
                        if ":" in sub_content:
                            sk, sv = sub_content.split(":", 1)
                            sv_str = sv.strip()
                            idx += 1
                            if sv_str:
                                item_dict[sk.strip()] = _parse_scalar(sv_str)
                            elif idx < len(lines) and lines[idx][0] > sub_ind:
                                sub_val, idx = parse_block(idx, lines[idx][0])
                                item_dict[sk.strip()] = sub_val
                            else:
                                item_dict[sk.strip()] = None
                        else:
                            break
                    arr.append(item_dict)
                else:
                    arr.append(_parse_scalar(rest))
            return arr, idx
        else:
            mapping: Dict[str, Any] = {}
            while idx < len(lines):
                ind, content = lines[idx]
                if ind < base_indent or content.startswith("- ") or content == "-":
                    break
                if ":" in content:
                    k, v = content.split(":", 1)
                    key = k.strip().strip('"').strip("'")
                    v_str = v.strip()
                    idx += 1
                    if v_str:
                        mapping[key] = _parse_scalar(v_str)
                    else:
                        if idx < len(lines) and lines[idx][0] > ind:
                            sub, idx = parse_block(idx, lines[idx][0])
                            mapping[key] = sub
                        else:
                            mapping[key] = {}
                else:
                    idx += 1
            return mapping, idx

    result, _ = parse_block(0, lines[0][0] if lines else 0)
    return result


def load_yaml_file(path: str) -> Dict[str, Any]:
    with open(path, "r", encoding="utf-8") as f:
        text = f.read()
    try:
        import yaml  # type: ignore

        return yaml.safe_load(text)
    except ImportError:
        return _fallback_parse_yaml(text)
