const { onCall, onRequest, HttpsError } = require("firebase-functions/v2/https");
const { setGlobalOptions } = require("firebase-functions/v2");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");

admin.initializeApp();
setGlobalOptions({ region: "asia-east1" });

const lineChannelId = defineSecret("LINE_CHANNEL_ID");
const lineChannelSecret = defineSecret("LINE_CHANNEL_SECRET");
const db = admin.firestore();

async function getLineProfile(accessToken) {
  const res = await fetch("https://api.line.me/v2/profile", {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!res.ok) throw new HttpsError("unauthenticated", "Invalid LINE token");
  return res.json();
}

async function upsertFirebaseUser(uid, displayName, photoURL) {
  try {
    await admin.auth().updateUser(uid, { displayName, photoURL });
  } catch (_) {
    await admin.auth().createUser({ uid, displayName, photoURL });
  }
}

async function resolveLineUid(lineUserId) {
  const doc = await db.collection("lineLinks").doc(lineUserId).get();
  if (doc.exists) return doc.data().firebaseUid;
  return `line:${lineUserId}`;
}

// Mobile: verify LINE access token, return Firebase custom token
exports.lineLogin = onCall(async (request) => {
  const { accessToken } = request.data;
  if (!accessToken) throw new HttpsError("invalid-argument", "Missing accessToken");

  const profile = await getLineProfile(accessToken);
  const uid = await resolveLineUid(profile.userId);
  await upsertFirebaseUser(uid, profile.displayName, profile.pictureUrl);

  const customToken = await admin.auth().createCustomToken(uid);
  return { customToken };
});

// Web: exchange OAuth code for Firebase custom token
exports.lineExchangeCode = onCall({ secrets: [lineChannelId, lineChannelSecret] }, async (request) => {
  const { code, redirectUri } = request.data;
  if (!code || !redirectUri)
    throw new HttpsError("invalid-argument", "Missing code or redirectUri");

  const params = new URLSearchParams({
    grant_type: "authorization_code",
    code,
    redirect_uri: redirectUri,
    client_id: lineChannelId.value().trim(),
    client_secret: lineChannelSecret.value().trim(),
  });

  const tokenRes = await fetch("https://api.line.me/oauth2/v2.1/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: params.toString(),
  });
  if (!tokenRes.ok)
    throw new HttpsError("unauthenticated", "Failed to exchange LINE code");

  const { access_token } = await tokenRes.json();
  const profile = await getLineProfile(access_token);
  const uid = await resolveLineUid(profile.userId);
  await upsertFirebaseUser(uid, profile.displayName, profile.pictureUrl);

  const customToken = await admin.auth().createCustomToken(uid);
  return { customToken };
});

// HTTP endpoint for LINE login (supports both accessToken and code flow)
exports.lineExchangeCodeWeb = onRequest({ cors: true, region: "asia-east1", secrets: [lineChannelId, lineChannelSecret] }, async (req, res) => {
  if (req.method !== "POST") return res.status(405).send("Method Not Allowed");

  try {
    const { code, redirectUri, accessToken } = req.body;

    let profile;
    if (accessToken) {
      profile = await getLineProfile(accessToken);
    } else if (code && redirectUri) {
      const params = new URLSearchParams({
        grant_type: "authorization_code",
        code,
        redirect_uri: redirectUri,
        client_id: lineChannelId.value().trim(),
        client_secret: lineChannelSecret.value().trim(),
      });

      const tokenRes = await fetch("https://api.line.me/oauth2/v2.1/token", {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: params.toString(),
      });
      if (!tokenRes.ok)
        return res.status(401).json({ error: "Failed to exchange LINE code" });

      const { access_token } = await tokenRes.json();
      profile = await getLineProfile(access_token);
    } else {
      return res.status(400).json({ error: "Missing accessToken or code+redirectUri" });
    }

    const uid = await resolveLineUid(profile.userId);
    await upsertFirebaseUser(uid, profile.displayName, profile.pictureUrl);

    const customToken = await admin.auth().createCustomToken(uid);
    return res.json({ customToken });
  } catch (error) {
    console.error("lineExchangeCodeWeb error:", error);
    return res.status(500).json({ error: error.message });
  }
});

// Link LINE account to current Firebase account (callable)
exports.linkLine = onCall(async (request) => {
  if (!request.auth)
    throw new HttpsError("unauthenticated", "Must be signed in");

  const { accessToken } = request.data;
  if (!accessToken) throw new HttpsError("invalid-argument", "Missing accessToken");

  const profile = await getLineProfile(accessToken);
  const firebaseUid = request.auth.uid;

  await db.collection("lineLinks").doc(profile.userId).set({
    firebaseUid,
    lineDisplayName: profile.displayName,
    linkedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  await db.collection("users").doc(firebaseUid).set(
    { lineUserId: profile.userId, lineDisplayName: profile.displayName },
    { merge: true }
  );

  return { success: true, lineDisplayName: profile.displayName };
});

// HTTP endpoint for LINE account linking (supports both accessToken and code flow)
exports.linkLineWeb = onRequest({ cors: true, region: "asia-east1", secrets: [lineChannelId, lineChannelSecret] }, async (req, res) => {
  if (req.method !== "POST") return res.status(405).send("Method Not Allowed");

  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer "))
    return res.status(401).json({ error: "Unauthorized" });

  try {
    const idToken = authHeader.split("Bearer ")[1];
    const decoded = await admin.auth().verifyIdToken(idToken);
    const firebaseUid = decoded.uid;

    const { code, redirectUri, accessToken } = req.body;

    let profile;
    if (accessToken) {
      profile = await getLineProfile(accessToken);
    } else if (code && redirectUri) {
      const params = new URLSearchParams({
        grant_type: "authorization_code",
        code,
        redirect_uri: redirectUri,
        client_id: lineChannelId.value().trim(),
        client_secret: lineChannelSecret.value().trim(),
      });

      const tokenRes = await fetch("https://api.line.me/oauth2/v2.1/token", {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: params.toString(),
      });
      if (!tokenRes.ok)
        return res.status(401).json({ error: "Failed to exchange LINE code" });

      const { access_token } = await tokenRes.json();
      profile = await getLineProfile(access_token);
    } else {
      return res.status(400).json({ error: "Missing accessToken or code+redirectUri" });
    }

    await db.collection("lineLinks").doc(profile.userId).set({
      firebaseUid,
      lineDisplayName: profile.displayName,
      linkedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await db.collection("users").doc(firebaseUid).set(
      { lineUserId: profile.userId, lineDisplayName: profile.displayName },
      { merge: true }
    );

    return res.json({ lineDisplayName: profile.displayName });
  } catch (error) {
    console.error("linkLineWeb error:", error);
    return res.status(500).json({ error: error.message });
  }
});

