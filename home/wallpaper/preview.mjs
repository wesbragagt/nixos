import { spawn, spawnSync } from "node:child_process";
import { copyFileSync, existsSync, mkdtempSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const [source, catalog] = process.argv.slice(2);
if (!source || !catalog) throw new Error("Usage: wallpaper-preview HTML");

const cache = spawnSync("python3", [catalog, "cache", source], { encoding: "utf8" });
if (cache.status !== 0) throw new Error(cache.stderr.trim());
const output = cache.stdout.trim();
if (existsSync(output)) {
  console.log(pathToFileURL(output).href);
  process.exit(0);
}

const temporary = mkdtempSync(join(tmpdir(), "wallpaper-preview-"));
const chrome = spawn("chromium", [
  "--headless", "--disable-gpu", "--remote-debugging-port=0",
  "--disable-background-networking", "--user-data-dir=" + join(temporary, "profile"), "about:blank",
], { stdio: ["ignore", "ignore", "pipe"] });
try {
  const endpoint = await new Promise((resolve, reject) => {
    let output = "";
    const timeout = setTimeout(() => reject(new Error("Chromium startup timed out")), 15000);
    chrome.stderr.on("data", chunk => {
      output += chunk;
      const match = output.match(/DevTools listening on (ws:\/\/[^\s]+)/);
      if (match) {
        clearTimeout(timeout);
        resolve(new URL(match[1]));
      }
    });
    chrome.on("error", reject);
    chrome.on("exit", code => reject(new Error(`Chromium exited ${code}`)));
  });
  const pages = await (await fetch(`http://${endpoint.host}/json/list`)).json();
  const page = pages.find(target => target.type === "page" && target.url === "about:blank");
  if (!page) throw new Error("Chromium preview tab not found");
  const socket = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = reject;
  });
  let id = 0;
  const pending = new Map();
  socket.onmessage = event => {
    const message = JSON.parse(event.data);
    if (!pending.has(message.id)) return;
    const { resolve, reject } = pending.get(message.id);
    pending.delete(message.id);
    if (message.error) reject(new Error(message.error.message));
    else resolve(message.result);
  };
  const call = (method, params = {}) => new Promise((resolve, reject) => {
    const requestId = ++id;
    const timeout = setTimeout(() => {
      pending.delete(requestId);
      reject(new Error(`Chromium request timed out: ${method}`));
    }, 15000);
    pending.set(requestId, {
      resolve: result => { clearTimeout(timeout); resolve(result); },
      reject: error => { clearTimeout(timeout); reject(error); },
    });
    socket.send(JSON.stringify({ id: requestId, method, params }));
  });
  await call("Emulation.setDeviceMetricsOverride", {
    width: 480, height: 270, deviceScaleFactor: 1, mobile: false,
  });
  await call("Emulation.setScriptExecutionDisabled", { value: true });
  await call("Page.enable");
  const loaded = new Promise((resolve, reject) => {
    const timeout = setTimeout(() => reject(new Error("Wallpaper load timed out")), 15000);
    socket.addEventListener("message", event => {
      if (JSON.parse(event.data).method === "Page.loadEventFired") {
        clearTimeout(timeout);
        resolve();
      }
    });
  });
  await call("Page.navigate", { url: pathToFileURL(source).href });
  await loaded;
  const frames = [];
  for (let i = 0; i < 16; i++) {
    await call("Runtime.evaluate", {
      expression: `document.querySelectorAll("svg").forEach(s=>{s.pauseAnimations();s.setCurrentTime(${i * .4})});document.getAnimations().forEach(a=>{a.pause();a.currentTime=${i * 400}})`,
    });
    const screenshot = await call("Page.captureScreenshot", { format: "png" });
    const frame = join(temporary, `frame-${i}.png`);
    writeFileSync(frame, Buffer.from(screenshot.data, "base64"));
    frames.push(frame);
  }
  socket.close();
  const result = spawnSync("python3", [catalog, "encode", join(temporary, "preview.gif"), ...frames], { encoding: "utf8" });
  if (result.status !== 0) throw new Error(result.stderr.trim());
  // The cache directory and the temporary directory may be on different filesystems.
  const staged = output + "." + process.pid + ".tmp";
  copyFileSync(join(temporary, "preview.gif"), staged);
  renameSync(staged, output);
} finally {
  if (chrome.exitCode === null && chrome.signalCode === null) {
    const exited = new Promise(resolve => chrome.once("exit", resolve));
    chrome.kill();
    const timer = setTimeout(() => chrome.kill("SIGKILL"), 3000);
    await exited;
    clearTimeout(timer);
  }
  rmSync(temporary, { recursive: true, force: true, maxRetries: 3, retryDelay: 100 });
}
console.log(pathToFileURL(output).href);
