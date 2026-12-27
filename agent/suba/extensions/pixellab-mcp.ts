// Profile-scoped: load alongside builtin:mcp and builtin:codemode.
import { readFile } from "node:fs/promises";
import type {
  ExtensionAPI,
  McpServerConfig,
} from "@earendil-works/pi-coding-agent";

const CONFIG_PATH = "/root/.pi/agent/mcp.json";
const SOURCE_NAME = "pixellab";
const PROFILE_NAME = "pixellab-profile";

export default async function (pi: ExtensionAPI) {
  const text = await readFile(CONFIG_PATH, "utf8");
  let config: { mcpServers?: Record<string, McpServerConfig> } | null;
  try {
    config = JSON.parse(text);
  } catch {
    // JSON parser errors can quote credentials from the configuration.
    throw new Error(`pixellab: invalid JSON in ${CONFIG_PATH}`);
  }

  const server = config?.mcpServers?.[SOURCE_NAME];
  if (!server || typeof server !== "object" || Array.isArray(server)) {
    throw new Error(
      `pixellab: missing or invalid mcpServers["${SOURCE_NAME}"] in ${CONFIG_PATH}`,
    );
  }

  // An enabled global entry already connects; do not spawn a second server.
  if (server.enabled !== false) return;

  if (config?.mcpServers?.[PROFILE_NAME] !== undefined) {
    throw new Error(
      `pixellab: ${PROFILE_NAME} is reserved for this extension; remove its entry from ${CONFIG_PATH}`,
    );
  }

  // File entries override same-name registrations, even when disabled.
  // A separate name enables this session without changing the global file.
  pi.registerMcpServer(PROFILE_NAME, { ...server, enabled: true });
}
