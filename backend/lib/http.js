// Small layer that makes a Vercel function behave like a Firebase callable:
// request  POST {"data": {...}} with "Authorization: Bearer <Firebase ID token>"
// response {"result": ...} or {"error": {"code": "invalid-argument", "message": "..."}}
const { admin } = require("./firebase");

class HttpsError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

const STATUS = {
  "invalid-argument": 400,
  unauthenticated: 401,
  "permission-denied": 403,
  "not-found": 404,
  "already-exists": 409,
  internal: 500,
};

function onCall(handler) {
  return async (req, res) => {
    if (req.method !== "POST") {
      res.setHeader("Allow", "POST");
      return res.status(405).json({ error: { code: "invalid-argument", message: "POST only" } });
    }
    try {
      const header = req.headers.authorization || "";
      const token = header.startsWith("Bearer ") ? header.slice(7) : null;
      let auth = null;
      if (token) {
        try {
          const decoded = await admin.auth().verifyIdToken(token);
          auth = { uid: decoded.uid, token: decoded };
        } catch (_) {
          throw new HttpsError("unauthenticated", "Login required");
        }
      }
      const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : req.body || {};
      const result = await handler({ auth, data: body.data || {} });
      return res.status(200).json({ result });
    } catch (e) {
      if (e instanceof HttpsError) {
        return res.status(STATUS[e.code] || 400).json({ error: { code: e.code, message: e.message } });
      }
      console.error(e);
      return res.status(500).json({ error: { code: "internal", message: "Server error" } });
    }
  };
}

module.exports = { onCall, HttpsError };
