const http = require("http");
const fs = require("fs");
const path = require("path");

const root = process.cwd();
const startPort = Number(process.env.PORT || 8765);
const portFile = path.join(root, ".server-port");

const mimeTypes = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".md": "text/markdown; charset=utf-8",
  ".txt": "text/plain; charset=utf-8"
};

function safePath(requestUrl) {
  const url = new URL(requestUrl, "http://localhost");
  const requestedPath = decodeURIComponent(url.pathname === "/" ? "/index.html" : url.pathname);
  const resolved = path.resolve(root, `.${requestedPath}`);
  if (!resolved.startsWith(root)) {
    return null;
  }
  return resolved;
}

function createServer() {
  return http.createServer((request, response) => {
    const filePath = safePath(request.url);
    if (!filePath) {
      response.writeHead(403);
      response.end("Forbidden");
      return;
    }

    fs.readFile(filePath, (error, data) => {
      if (error) {
        response.writeHead(error.code === "ENOENT" ? 404 : 500);
        response.end(error.code === "ENOENT" ? "Not found" : "Server error");
        return;
      }

      const extension = path.extname(filePath).toLowerCase();
      response.writeHead(200, {
        "Content-Type": mimeTypes[extension] || "application/octet-stream",
        "Cache-Control": "no-store"
      });
      response.end(data);
    });
  });
}

function listen(port) {
  const server = createServer();
  server.on("error", error => {
    if (error.code === "EADDRINUSE" && port < startPort + 20) {
      listen(port + 1);
      return;
    }
    console.error(error);
    process.exit(1);
  });
  server.listen(port, "127.0.0.1", () => {
    fs.writeFileSync(portFile, String(port));
    console.log(`AI Demo Builder running at http://127.0.0.1:${port}/`);
  });
}

listen(startPort);
