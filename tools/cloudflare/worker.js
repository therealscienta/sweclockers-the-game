// Serves index.wasm from index.wasm.gz. Cloudflare's static assets hold at most 25 MiB a file and the
// Godot web export's index.wasm is about 38 MiB, so tools/pack_cloudflare.py stores it gzipped (about
// 10 MiB) and this Worker hands it to the browser as the gzip-encoded wasm it is. Every other file is
// served by the static assets directly: wrangler.jsonc runs the Worker first for /index.wasm only.
export default {
  async fetch(request, env) {
    const gz = await env.ASSETS.fetch(new Request(new URL("/index.wasm.gz", request.url), request));
    if (!gz.ok) return gz;
    const headers = new Headers(gz.headers);
    headers.set("Content-Type", "application/wasm");
    headers.set("Content-Encoding", "gzip");
    headers.set("Cache-Control", "public, max-age=3600");
    // encodeBody "manual": the bytes are gzip already, so the runtime must not compress them again.
    return new Response(request.method === "HEAD" ? null : gz.body, { status: 200, headers, encodeBody: "manual" });
  },
};
