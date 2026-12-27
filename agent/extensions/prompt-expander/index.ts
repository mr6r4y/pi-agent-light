import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { getPackageDir, parseFrontmatter, type ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { registerExpander } from "./expand.ts";

export default function promptExpander(pi: ExtensionAPI) {
    const agentDir = fileURLToPath(new URL("../../", import.meta.url));
    return registerExpander(pi, agentDir, join(getPackageDir(), "dist", "core"), parseFrontmatter);
}
