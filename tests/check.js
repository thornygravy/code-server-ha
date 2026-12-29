// Opens the sample files with the Home Assistant extension that is in the image.
// tests/valid is accepted by Home Assistant 2023.11.3 and has to give no errors.
// tests/broken has two typos and has to give errors, which proves the checks are really running.
//
//   node check.js <extension folder> <tests folder>
const { spawn } = require("child_process");
const fs = require("fs");
const path = require("path");

const [extension, tests] = process.argv.slice(2).map((p) => path.resolve(p));
const server = path.join(extension, "out/server/server.js");

function check(dir) {
  const files = fs.readdirSync(dir).filter((f) => f.endsWith(".yaml"));
  const found = {};
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [server, "--stdio"], { cwd: dir, stdio: ["pipe", "pipe", "inherit"] });
    const send = (message) => {
      const body = JSON.stringify({ jsonrpc: "2.0", ...message });
      child.stdin.write(`Content-Length: ${Buffer.byteLength(body)}\r\n\r\n${body}`);
    };
    const open = () => {
      for (const f of files) {
        const file = path.join(dir, f);
        send({
          method: "textDocument/didOpen",
          params: { textDocument: { uri: `file://${file}`, languageId: "home-assistant", version: 1, text: fs.readFileSync(file, "utf8") } },
        });
      }
    };
    let buffer = Buffer.alloc(0);
    child.stdout.on("data", (chunk) => {
      buffer = Buffer.concat([buffer, chunk]);
      for (;;) {
        const end = buffer.indexOf("\r\n\r\n");
        if (end < 0) return;
        const length = Number(/Content-Length: (\d+)/i.exec(buffer.subarray(0, end))[1]);
        if (buffer.length < end + 4 + length) return;
        const message = JSON.parse(buffer.subarray(end + 4, end + 4 + length));
        buffer = buffer.subarray(end + 4 + length);
        if (message.id === 1) {
          send({ method: "initialized", params: {} });
          setTimeout(open, 5000); // the extension loads its rules first
        }
        if (message.method === "textDocument/publishDiagnostics") {
          found[path.basename(message.params.uri)] = message.params.diagnostics;
        }
      }
    });
    let done = false;
    child.on("exit", (code) => done || reject(new Error(`The extension stopped early (exit code ${code})`)));
    send({ id: 1, method: "initialize", params: { processId: null, rootUri: `file://${dir}`, capabilities: {} } });
    setTimeout(() => {
      done = true;
      child.kill();
      const missing = files.filter((f) => !found[f]);
      if (missing.length) return reject(new Error(`No answer for ${missing.join(", ")}`));
      resolve(Object.entries(found).flatMap(([f, list]) => list.map((d) => `${f}:${d.range.start.line + 1} ${d.message}`)));
    }, 20000);
  });
}

(async () => {
  const valid = await check(path.join(tests, "valid"));
  const broken = await check(path.join(tests, "broken"));
  console.log(`valid files:  ${valid.length} errors`, valid);
  console.log(`broken files: ${broken.length} errors`, broken);
  if (valid.length) throw new Error("Valid Home Assistant files were marked as errors");
  if (!broken.some((e) => e.includes("evnt"))) throw new Error("The typos were not found, so the checks are not running");
  console.log("OK");
})().catch((error) => {
  console.error(`FAILED: ${error.message}`);
  process.exit(1);
});
