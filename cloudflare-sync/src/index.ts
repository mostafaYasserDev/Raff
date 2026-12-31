export interface Env {
  DB: D1Database;
  AUTH_PEPPER?: string;
}

const MAX_BLOB_BYTES = 512 * 1024; // 512 KB hard cap per encrypted .raff backup

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "X-Content-Type-Options": "nosniff",
      "Cache-Control": "no-store",
    },
  });
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

async function hashAuthToken(
  authHash: string,
  accountId: string,
  pepper: string
): Promise<string> {
  const data = new TextEncoder().encode(
    `raff-d1-auth-v2:${pepper}:${accountId}:${authHash}`
  );
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (url.pathname === "/health") {
      return jsonResponse({
        ok: true,
        service: "raff-sync",
        maxBlobBytes: MAX_BLOB_BYTES,
      });
    }

    if (url.pathname !== "/v1/sync") {
      return jsonResponse({ error: "not_found" }, 404);
    }

    const accountId = (request.headers.get("X-Raff-Account") || "").trim();
    const authHash = (request.headers.get("X-Raff-Auth") || "").trim();

    if (!/^[a-f0-9]{32,64}$/.test(accountId) || !/^[a-f0-9]{64}$/.test(authHash)) {
      return jsonResponse({ error: "invalid_credentials" }, 400);
    }

    const storedAuthCandidate = await hashAuthToken(
      authHash,
      accountId,
      env.AUTH_PEPPER || ""
    );

    // Fetch ONLY lightweight metadata first (never pull 512 KB blob before auth!).
    const meta = await env.DB.prepare(
      "SELECT auth_hash, size_bytes, version, updated_at FROM sync_blobs WHERE account_id = ?"
    )
      .bind(accountId)
      .first<{
        auth_hash: string;
        size_bytes: number;
        version: number;
        updated_at: string;
      }>();

    // Backwards-accept raw hash once if migrating an old row, then upgrade on PUT.
    const matchesAuth = (stored: string) =>
      constantTimeEqual(stored, storedAuthCandidate) ||
      constantTimeEqual(stored, authHash);

    if (request.method === "PUT") {
      if (meta && !matchesAuth(meta.auth_hash)) {
        return jsonResponse({ error: "unauthorized" }, 401);
      }

      // Optimistic concurrency check (prevents silent blind overwrites!)
      const expectedHeader = request.headers.get("X-Raff-Expected-Version");
      if (expectedHeader !== null && expectedHeader.trim() !== "") {
        const expectedVersion = Number(expectedHeader);
        const currentVersion = meta ? meta.version : 0;
        if (!Number.isInteger(expectedVersion) || expectedVersion !== currentVersion) {
          return jsonResponse(
            { error: "conflict", currentVersion },
            409
          );
        }
      }

      const bytes = new Uint8Array(await request.arrayBuffer());
      if (bytes.byteLength === 0) {
        return jsonResponse({ error: "empty_blob" }, 400);
      }
      if (bytes.byteLength > MAX_BLOB_BYTES) {
        return jsonResponse(
          { error: "blob_too_large", maxBlobBytes: MAX_BLOB_BYTES },
          413
        );
      }
      const now = new Date().toISOString();
      const nextVersion = meta ? meta.version + 1 : 1;
      await env.DB.prepare(
        `INSERT INTO sync_blobs (account_id, auth_hash, blob, size_bytes, version, updated_at)
         VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT(account_id) DO UPDATE SET
           auth_hash = excluded.auth_hash,
           blob = excluded.blob,
           size_bytes = excluded.size_bytes,
           version = excluded.version,
           updated_at = excluded.updated_at`
      )
        .bind(accountId, storedAuthCandidate, bytes, bytes.byteLength, nextVersion, now)
        .run();

      return jsonResponse({
        ok: true,
        sizeBytes: bytes.byteLength,
        version: nextVersion,
        updatedAt: now,
      });
    }

    if (request.method === "GET") {
      if (!meta) {
        return jsonResponse({ error: "not_found" }, 404);
      }
      if (!matchesAuth(meta.auth_hash)) {
        return jsonResponse({ error: "unauthorized" }, 401);
      }
      // Pull blob ONLY after authentication succeeds!
      const row = await env.DB.prepare(
        "SELECT blob FROM sync_blobs WHERE account_id = ?"
      )
        .bind(accountId)
        .first<{ blob: ArrayBuffer }>();
      if (!row) {
        return jsonResponse({ error: "not_found" }, 404);
      }
      return new Response(row.blob, {
        status: 200,
        headers: {
          "Content-Type": "application/octet-stream",
          "X-Content-Type-Options": "nosniff",
          "Cache-Control": "no-store",
          "X-Raff-Version": String(meta.version),
          "X-Raff-Updated-At": meta.updated_at,
        },
      });
    }

    if (request.method === "DELETE") {
      if (!meta) {
        return jsonResponse({ ok: true, deleted: false });
      }
      if (!matchesAuth(meta.auth_hash)) {
        return jsonResponse({ error: "unauthorized" }, 401);
      }
      await env.DB.prepare("DELETE FROM sync_blobs WHERE account_id = ?")
        .bind(accountId)
        .run();
      return jsonResponse({ ok: true, deleted: true });
    }

    return jsonResponse({ error: "method_not_allowed" }, 405);
  },
};
