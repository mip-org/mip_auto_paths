/**
 * OpenRouter agentic loop: the model explores the package tree through
 * list_files / read_file tools and finishes by calling submit_mip_yaml.
 * The system prompt is agent_prompt.md — the same instructions used to
 * author the fex/ ground truths.
 */
import type { AgentResult, PkgTree } from "../types";
import { listFiles, readFile } from "./tools";

const OPENROUTER_URL = "https://openrouter.ai/api/v1/chat/completions";
const MAX_STEPS = 80;

const TOOLS = [
  {
    type: "function",
    function: {
      name: "list_files",
      description:
        "Recursively list files and directories under a directory of the package tree. Directories end with '/'. Large listings are truncated; list a subdirectory to see more.",
      parameters: {
        type: "object",
        properties: {
          dir: {
            type: "string",
            description:
              "Directory relative to the package root. Omit or '.' for the root.",
          },
        },
      },
    },
  },
  {
    type: "function",
    function: {
      name: "read_file",
      description:
        "Read a text file from the package tree. Long files are truncated.",
      parameters: {
        type: "object",
        properties: {
          path: {
            type: "string",
            description: "File path relative to the package root.",
          },
        },
        required: ["path"],
      },
    },
  },
  {
    type: "function",
    function: {
      name: "submit_mip_yaml",
      description:
        "Submit the final, complete mip.yaml. Call exactly once, when you are done exploring.",
      parameters: {
        type: "object",
        properties: {
          mip_yaml: {
            type: "string",
            description: "The complete mip.yaml file content.",
          },
          notes: {
            type: "string",
            description: "Short notes on any borderline calls you made.",
          },
        },
        required: ["mip_yaml"],
      },
    },
  },
];

const WORKFLOW_ADDENDUM = `

## How you will work here

The package source tree is available through tools:

- \`list_files({dir})\` — recursive listing under a directory (default: the
  package root). Directories end with "/".
- \`read_file({path})\` — read a file's contents.

Explore as much as you need (README, any setup/startup script, Contents.m,
key sources). When you are confident, call \`submit_mip_yaml\` with the
complete mip.yaml text, plus short notes on any borderline calls. Do not
print the yaml as a plain message — submit it through the tool.`;

interface ChatMessage {
  role: "system" | "user" | "assistant" | "tool";
  content: string | null;
  tool_calls?: ToolCall[];
  tool_call_id?: string;
}

interface ToolCall {
  id: string;
  type: "function";
  function: { name: string; arguments: string };
}

export async function runAgent(opts: {
  apiKey: string;
  model: string;
  tree: PkgTree;
  promptMd: string;
  onLog: (line: string) => void;
}): Promise<AgentResult> {
  const { apiKey, model, tree, promptMd, onLog } = opts;

  const messages: ChatMessage[] = [
    { role: "system", content: promptMd + WORKFLOW_ADDENDUM },
    {
      role: "user",
      content:
        "Write the mip.yaml for the package whose source tree the tools expose. " +
        "Top-level listing:\n\n" +
        listFiles(tree, ".", 1),
    },
  ];

  let promptTokens = 0;
  let completionTokens = 0;

  for (let step = 1; step <= MAX_STEPS; step++) {
    const resp = await fetch(OPENROUTER_URL, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
        "HTTP-Referer": "https://github.com/mip-org/mip_auto_paths",
        "X-Title": "mip auto_paths eval",
      },
      body: JSON.stringify({ model, messages, tools: TOOLS }),
    });
    if (!resp.ok) {
      const body = await resp.text();
      throw new Error(`OpenRouter HTTP ${resp.status}: ${body.slice(0, 500)}`);
    }
    const data = await resp.json();
    if (data.error) {
      throw new Error(`OpenRouter error: ${JSON.stringify(data.error)}`);
    }
    promptTokens += data.usage?.prompt_tokens ?? 0;
    completionTokens += data.usage?.completion_tokens ?? 0;

    const msg = data.choices?.[0]?.message as ChatMessage | undefined;
    if (!msg) {
      throw new Error("OpenRouter returned no message");
    }
    messages.push(msg);

    if (msg.tool_calls && msg.tool_calls.length > 0) {
      for (const tc of msg.tool_calls) {
        let args: Record<string, unknown>;
        try {
          args = tc.function.arguments ? JSON.parse(tc.function.arguments) : {};
        } catch {
          args = {};
        }
        const name = tc.function.name;

        if (name === "submit_mip_yaml") {
          const yamlText = String(args.mip_yaml ?? "");
          onLog(`✓ submit_mip_yaml (${yamlText.split("\n").length} lines)`);
          if (!yamlText.trim()) {
            throw new Error("Agent submitted an empty mip.yaml");
          }
          return {
            yamlText,
            notes: String(args.notes ?? ""),
            steps: step,
            promptTokens,
            completionTokens,
          };
        }

        let result: string;
        if (name === "list_files") {
          const dir = String(args.dir ?? ".");
          onLog(`→ list_files(${dir})`);
          result = listFiles(tree, dir);
        } else if (name === "read_file") {
          const path = String(args.path ?? "");
          onLog(`→ read_file(${path})`);
          result = readFile(tree, path);
        } else {
          result = `Unknown tool: ${name}`;
        }
        messages.push({
          role: "tool",
          tool_call_id: tc.id,
          content: result,
        });
      }
      continue;
    }

    // Some models answer in plain text instead of calling the submit tool;
    // accept a fenced yaml block as the submission.
    const content = typeof msg.content === "string" ? msg.content : "";
    const fence = content.match(/```ya?ml\n([\s\S]*?)```/);
    if (fence) {
      onLog("✓ yaml received (plain message)");
      return {
        yamlText: fence[1],
        notes: content.replace(fence[0], "").trim(),
        steps: step,
        promptTokens,
        completionTokens,
      };
    }
    onLog("… nudging the model to use the tools");
    messages.push({
      role: "user",
      content:
        "Use list_files / read_file to explore, and finish by calling submit_mip_yaml.",
    });
  }
  throw new Error(`Agent did not submit a mip.yaml within ${MAX_STEPS} steps`);
}

/** Models that support tool calling, for the model picker datalist. */
export async function fetchToolModels(): Promise<string[]> {
  const resp = await fetch("https://openrouter.ai/api/v1/models");
  if (!resp.ok) return [];
  const data = await resp.json();
  const models: string[] = [];
  for (const m of data.data ?? []) {
    const params: string[] = m.supported_parameters ?? [];
    if (params.includes("tools")) models.push(m.id);
  }
  return models.sort();
}
