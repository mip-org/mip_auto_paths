/**
 * Tool implementations backed by the in-memory package tree.
 */
import type { PkgTree } from "../types";

const MAX_LIST_LINES = 3000;
const MAX_READ_CHARS = 60000;

function normDir(dir: string): string {
  const d = dir.replace(/\\/g, "/").replace(/^\.\//, "").replace(/\/+$/, "");
  return d === "" || d === "." ? "" : d;
}

/** Recursive listing under `dir`; directories end with "/". `maxDepth`
 *  limits nesting relative to `dir` (Infinity = full tree). */
export function listFiles(tree: PkgTree, dir = ".", maxDepth = Infinity): string {
  const base = normDir(dir);
  const prefix = base === "" ? "" : base + "/";

  const dirSet = new Set(tree.dirs);
  if (base !== "" && !dirSet.has(base)) {
    return `No such directory: ${dir}`;
  }

  const depthOf = (rel: string) => rel.split("/").length;
  const lines: string[] = [];
  for (const d of tree.dirs) {
    if (!d.startsWith(prefix) || d === base) continue;
    const rel = d.slice(prefix.length);
    if (depthOf(rel) <= maxDepth) lines.push(rel + "/");
  }
  for (const f of tree.files) {
    if (!f.path.startsWith(prefix)) continue;
    const rel = f.path.slice(prefix.length);
    if (depthOf(rel) <= maxDepth) {
      lines.push(`${rel} (${f.content.length} bytes)`);
    }
  }
  lines.sort();
  if (lines.length === 0) return "(empty)";
  if (lines.length > MAX_LIST_LINES) {
    const omitted = lines.length - MAX_LIST_LINES;
    return (
      lines.slice(0, MAX_LIST_LINES).join("\n") +
      `\n… ${omitted} more entries omitted — list a subdirectory to see them`
    );
  }
  return lines.join("\n");
}

export function readFile(tree: PkgTree, path: string): string {
  const p = path.replace(/\\/g, "/").replace(/^\.\//, "");
  const file = tree.files.find((f) => f.path === p);
  if (!file) {
    return `No such file: ${path}`;
  }
  // Binary heuristic: NUL byte in the first 8k.
  const head = file.content.subarray(0, 8192);
  if (head.includes(0)) {
    return `<binary file, ${file.content.length} bytes>`;
  }
  const text = new TextDecoder("utf-8", { fatal: false }).decode(file.content);
  if (text.length > MAX_READ_CHARS) {
    return (
      text.slice(0, MAX_READ_CHARS) +
      `\n… [truncated: ${text.length - MAX_READ_CHARS} more characters]`
    );
  }
  return text;
}
