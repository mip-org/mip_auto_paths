/**
 * Parse an agent-authored mip.yaml, expand its path entries the way
 * mip.build.compute_addpaths does (including `recursive: true`, though the
 * agent prompt asks for explicit lists), and diff against the detector's
 * flat output.
 */
import YAML from "yaml";
import type { DetectorResult, PkgTree } from "./types";

export interface PathEntry {
  path: string;
  recursive?: boolean;
  exclude?: string[];
}

export interface ParsedMipYaml {
  paths: PathEntry[];
  extraPaths: Record<string, PathEntry[]>;
}

function toEntry(item: unknown): PathEntry | null {
  if (typeof item === "string") return { path: item };
  if (item && typeof item === "object") {
    const o = item as Record<string, unknown>;
    if (typeof o.path !== "string") return null;
    const e: PathEntry = { path: o.path };
    if (o.recursive === true) e.recursive = true;
    if (Array.isArray(o.exclude)) e.exclude = o.exclude.map(String);
    else if (typeof o.exclude === "string") e.exclude = [o.exclude];
    return e;
  }
  return null;
}

function toEntryList(v: unknown): PathEntry[] {
  if (!Array.isArray(v)) return [];
  return v.map(toEntry).filter((e): e is PathEntry => e !== null);
}

export function parseMipYaml(text: string): ParsedMipYaml {
  const doc = YAML.parse(text);
  if (!doc || typeof doc !== "object") {
    throw new Error("mip.yaml did not parse to a mapping");
  }
  const paths = toEntryList((doc as Record<string, unknown>).paths);
  const extraRaw = (doc as Record<string, unknown>).extra_paths;
  const extraPaths: Record<string, PathEntry[]> = {};
  if (extraRaw && typeof extraRaw === "object" && !Array.isArray(extraRaw)) {
    for (const [group, v] of Object.entries(extraRaw)) {
      extraPaths[group] = toEntryList(v);
    }
  }
  return { paths, extraPaths };
}

/** Normalize a package-relative path for set comparison. */
export function normPath(p: string): string {
  let s = p.replace(/\\/g, "/").replace(/\/+$/, "").replace(/^\.\/+/, "");
  s = s.replace(/\/{2,}/g, "/");
  return s === "" ? "." : s;
}

/** Directory index of the tree for existence checks and recursive walks. */
export interface DirIndex {
  dirs: Set<string>; // includes "."
  hasMFile: Map<string, boolean>;
  children: Map<string, string[]>; // dir -> child dir basenames
}

export function buildDirIndex(tree: PkgTree): DirIndex {
  const dirs = new Set<string>(["."]);
  for (const d of tree.dirs) dirs.add(normPath(d));
  const hasMFile = new Map<string, boolean>();
  for (const f of tree.files) {
    if (f.path.endsWith(".m")) {
      const slash = f.path.lastIndexOf("/");
      const dir = slash === -1 ? "." : f.path.slice(0, slash);
      hasMFile.set(normPath(dir), true);
    }
  }
  const children = new Map<string, string[]>();
  for (const d of dirs) {
    if (d === ".") continue;
    const slash = d.lastIndexOf("/");
    const parent = slash === -1 ? "." : d.slice(0, slash);
    const base = slash === -1 ? d : d.slice(slash + 1);
    if (!children.has(parent)) children.set(parent, []);
    children.get(parent)!.push(base);
  }
  return { dirs, hasMFile, children };
}

/** Port of mip.build.compute_addpaths' findRecursivePaths. */
function findRecursivePaths(
  dir: string,
  index: DirIndex,
  exclude: string[]
): string[] {
  const out: string[] = [];
  if (!index.dirs.has(dir)) return out;
  if (index.hasMFile.get(dir)) out.push(dir);
  for (const child of index.children.get(dir) ?? []) {
    if (
      child.startsWith(".") ||
      child.startsWith("@") ||
      child.startsWith("+") ||
      exclude.includes(child)
    ) {
      continue;
    }
    out.push(
      ...findRecursivePaths(dir === "." ? child : `${dir}/${child}`, index, exclude)
    );
  }
  return out;
}

export interface ExpandedEntries {
  paths: string[]; // normalized, deduped, in order
  missing: string[]; // listed entries that don't exist in the tree
}

/** Expand yaml path entries against the tree (compute_addpaths semantics). */
export function expandEntries(
  entries: PathEntry[],
  index: DirIndex
): ExpandedEntries {
  const paths: string[] = [];
  const missing: string[] = [];
  const seen = new Set<string>();
  const push = (p: string) => {
    if (!seen.has(p)) {
      seen.add(p);
      paths.push(p);
    }
  };
  for (const e of entries) {
    const p = normPath(e.path);
    if (e.recursive) {
      for (const r of findRecursivePaths(p, index, e.exclude ?? [])) push(r);
      if (!index.dirs.has(p)) missing.push(p);
    } else {
      push(p);
      if (!index.dirs.has(p)) missing.push(p);
    }
  }
  return { paths, missing };
}

export interface SectionDiff {
  section: string; // "paths" or "extra_paths: <group>"
  agreed: string[];
  agentOnly: string[];
  detectorOnly: string[];
  missingInTree: string[]; // agent entries that don't exist in the tree
}

export interface Comparison {
  sections: SectionDiff[];
  agree: boolean;
}

function diffSection(
  section: string,
  agent: ExpandedEntries,
  detector: string[]
): SectionDiff {
  const a = new Set(agent.paths);
  const d = new Set(detector.map(normPath));
  return {
    section,
    agreed: [...a].filter((p) => d.has(p)).sort(),
    agentOnly: [...a].filter((p) => !d.has(p)).sort(),
    detectorOnly: [...d].filter((p) => !a.has(p)).sort(),
    missingInTree: agent.missing,
  };
}

export function compareResults(
  agentYaml: ParsedMipYaml,
  detector: DetectorResult,
  tree: PkgTree
): Comparison {
  const index = buildDirIndex(tree);
  const sections: SectionDiff[] = [
    diffSection("paths", expandEntries(agentYaml.paths, index), detector.paths),
  ];
  const groups = new Set([
    ...Object.keys(agentYaml.extraPaths),
    ...Object.keys(detector.extra),
  ]);
  for (const g of [...groups].sort()) {
    sections.push(
      diffSection(
        `extra_paths: ${g}`,
        expandEntries(agentYaml.extraPaths[g] ?? [], index),
        detector.extra[g] ?? []
      )
    );
  }
  return {
    sections,
    agree: sections.every(
      (s) =>
        s.agentOnly.length === 0 &&
        s.detectorOnly.length === 0 &&
        s.missingInTree.length === 0
    ),
  };
}
