import { useEffect, useRef, useState } from "react";
import agentPromptMd from "../../agent_prompt.md?raw";
import { fetchToolModels, runAgent } from "./agent/agent";
import {
  compareResults,
  parseMipYaml,
  type Comparison,
} from "./compare";
import { runDetector } from "./detector/runDetector";
import { extractPackage } from "./extract";
import type { AgentResult, DetectorResult, PkgTree } from "./types";

const DEFAULT_MODEL = "openai/gpt-4.1-mini";
// The default before 2026-07-18; it was auto-persisted to localStorage, so
// migrate anyone who never explicitly picked a model.
const OLD_DEFAULT_MODEL = "anthropic/claude-sonnet-4.5";

interface LogLine {
  text: string;
  kind: "info" | "agent" | "error";
}

interface Results {
  name: string;
  tree: PkgTree;
  detector: DetectorResult;
  agent: AgentResult | null;
  agentParseError: string | null;
  comparison: Comparison | null;
}

export default function App() {
  const [apiKey, setApiKey] = useState(
    () => localStorage.getItem("openrouter_api_key") ?? ""
  );
  const [model, setModel] = useState(() => {
    const stored = localStorage.getItem("openrouter_model");
    return !stored || stored === OLD_DEFAULT_MODEL ? DEFAULT_MODEL : stored;
  });
  const [models, setModels] = useState<string[]>([]);
  const [running, setRunning] = useState(false);
  const [dragOver, setDragOver] = useState(false);
  const [log, setLog] = useState<LogLine[]>([]);
  const [results, setResults] = useState<Results | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const logEndRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    localStorage.setItem("openrouter_api_key", apiKey);
  }, [apiKey]);
  useEffect(() => {
    localStorage.setItem("openrouter_model", model);
  }, [model]);
  useEffect(() => {
    fetchToolModels().then(setModels).catch(() => {});
  }, []);
  useEffect(() => {
    logEndRef.current?.scrollIntoView({ block: "nearest" });
  }, [log]);

  const addLog = (text: string, kind: LogLine["kind"] = "info") =>
    setLog((prev) => [...prev, { text, kind }]);

  const run = async (file: File) => {
    setResults(null);
    setLog([]);
    setRunning(true);
    try {
      const name = file.name.replace(/\.zip$/i, "");
      addLog(`Package: ${name} (${(file.size / 1024).toFixed(0)} kB)`);

      const tree = extractPackage(new Uint8Array(await file.arrayBuffer()));
      addLog(`Extracted ${tree.files.length} files, ${tree.dirs.length} directories`);

      addLog("Running auto_determine_paths under numbl…");
      const detectorPromise = runDetector(tree);

      let agent: AgentResult | null = null;
      if (apiKey.trim()) {
        addLog(`Running AI agent (${model})…`);
        agent = await runAgent({
          apiKey: apiKey.trim(),
          model,
          tree,
          promptMd: agentPromptMd,
          onLog: (line) => addLog(line, "agent"),
        });
        addLog(
          `Agent finished in ${agent.steps} steps ` +
            `(${agent.promptTokens} prompt + ${agent.completionTokens} completion tokens)`
        );
      } else {
        addLog("No OpenRouter key — skipping the AI run (detector only)");
      }

      const detector = await detectorPromise;
      addLog(
        `Detector: ${detector.paths.length} paths, ` +
          `${Object.keys(detector.extra).length} extra group(s)`
      );

      let comparison: Comparison | null = null;
      let agentParseError: string | null = null;
      if (agent) {
        try {
          comparison = compareResults(parseMipYaml(agent.yamlText), detector, tree);
          addLog(comparison.agree ? "Agent and detector AGREE" : "Discrepancies found");
        } catch (err) {
          agentParseError = err instanceof Error ? err.message : String(err);
          addLog(`Could not parse the agent's yaml: ${agentParseError}`, "error");
        }
      }

      setResults({ name, tree, detector, agent, agentParseError, comparison });
    } catch (err) {
      addLog(err instanceof Error ? err.message : String(err), "error");
    } finally {
      setRunning(false);
    }
  };

  const onFiles = (files: FileList | null) => {
    if (running) return;
    const file = files?.[0];
    if (file) run(file);
  };

  return (
    <div className="app">
      <h1>mip auto_paths — AI vs detector</h1>
      <p className="tagline">
        Download a package zip from its MATLAB File Exchange page (the
        Download button) and drop it here. The zip is extracted in your
        browser; <code>auto_determine_paths</code> runs on it under numbl, an
        AI agent writes a <code>mip.yaml</code> from the same tree, and the
        two path lists are compared.
      </p>

      <div className="config">
        <label>
          OpenRouter API key
          <input
            type="password"
            value={apiKey}
            onChange={(e) => setApiKey(e.target.value)}
            placeholder="sk-or-… (stored in this browser only)"
          />
        </label>
        <label>
          Model
          <input
            type="text"
            value={model}
            onChange={(e) => setModel(e.target.value)}
            list="model-list"
            placeholder={DEFAULT_MODEL}
          />
          <datalist id="model-list">
            {models.map((m) => (
              <option key={m} value={m} />
            ))}
          </datalist>
        </label>
      </div>

      <div
        className={
          "dropzone" + (dragOver ? " dropzone-over" : "") + (running ? " dropzone-busy" : "")
        }
        onClick={() => {
          if (!running) fileInputRef.current?.click();
        }}
        onDragOver={(e) => {
          e.preventDefault();
          setDragOver(true);
        }}
        onDragLeave={() => setDragOver(false)}
        onDrop={(e) => {
          e.preventDefault();
          setDragOver(false);
          onFiles(e.dataTransfer.files);
        }}
      >
        {running ? "Running…" : "Drop a package zip here, or click to choose one"}
        <input
          ref={fileInputRef}
          type="file"
          accept=".zip,application/zip"
          hidden
          onChange={(e) => {
            onFiles(e.target.files);
            e.target.value = "";
          }}
        />
      </div>

      {log.length > 0 && (
        <div className="log">
          {log.map((l, i) => (
            <div key={i} className={`log-line log-${l.kind}`}>
              {l.text}
            </div>
          ))}
          <div ref={logEndRef} />
        </div>
      )}

      {results && <ResultsView r={results} />}
    </div>
  );
}

function ResultsView({ r }: { r: Results }) {
  return (
    <div className="results">
      {r.comparison && (
        <section>
          <h2>
            Comparison{" "}
            {r.comparison.agree ? (
              <span className="badge badge-ok">agree</span>
            ) : (
              <span className="badge badge-diff">discrepancies</span>
            )}
          </h2>
          {r.comparison.sections.map((s) => (
            <div key={s.section} className="section-diff">
              <h3>{s.section}</h3>
              {s.agentOnly.length === 0 &&
              s.detectorOnly.length === 0 &&
              s.missingInTree.length === 0 ? (
                <p className="agree-line">
                  ✓ {s.agreed.length === 0 ? "both empty" : `both: ${s.agreed.join(", ")}`}
                </p>
              ) : (
                <>
                  {s.agreed.length > 0 && (
                    <p className="agree-line">✓ both: {s.agreed.join(", ")}</p>
                  )}
                  {s.agentOnly.map((p) => (
                    <p key={"a" + p} className="diff-line diff-agent">
                      AI only: <code>{p}</code>
                    </p>
                  ))}
                  {s.detectorOnly.map((p) => (
                    <p key={"d" + p} className="diff-line diff-detector">
                      detector only: <code>{p}</code>
                    </p>
                  ))}
                  {s.missingInTree.map((p) => (
                    <p key={"m" + p} className="diff-line diff-missing">
                      AI listed a path that does not exist: <code>{p}</code>
                    </p>
                  ))}
                </>
              )}
            </div>
          ))}
        </section>
      )}

      <div className="columns">
        {r.agent && (
          <section>
            <h2>AI-generated mip.yaml</h2>
            {r.agentParseError && (
              <p className="diff-line diff-missing">
                yaml parse error: {r.agentParseError}
              </p>
            )}
            <pre>{r.agent.yamlText}</pre>
            {r.agent.notes && (
              <>
                <h3>Agent notes</h3>
                <p className="notes">{r.agent.notes}</p>
              </>
            )}
          </section>
        )}

        <section>
          <h2>Detector output</h2>
          <h3>paths</h3>
          <pre>{r.detector.paths.join("\n") || "(none)"}</pre>
          {Object.entries(r.detector.extra).map(([g, paths]) => (
            <div key={g}>
              <h3>extra_paths: {g}</h3>
              <pre>{paths.join("\n") || "(none)"}</pre>
            </div>
          ))}
        </section>
      </div>
    </div>
  );
}
