/** A file in the extracted package, path relative to the package root
 *  (forward slashes, no leading "./"). */
export interface PkgFile {
  path: string;
  content: Uint8Array;
}

/** The extracted package tree. `dirs` lists every directory (derived from
 *  file paths plus explicit archive entries, so empty directories are kept),
 *  relative to the root, excluding the root itself. */
export interface PkgTree {
  files: PkgFile[];
  dirs: string[];
}

/** Output of auto_determine_paths: flat, expanded path lists relative to the
 *  package root ("." = root). */
export interface DetectorResult {
  paths: string[];
  extra: Record<string, string[]>;
}

/** What the AI agent produced. */
export interface AgentResult {
  yamlText: string;
  notes: string;
  steps: number;
  promptTokens: number;
  completionTokens: number;
}
