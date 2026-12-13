// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright 2026 M. Drake Stapleton (Omega Mandate — Private Evaluation)
// Zero-tracker Native Messaging background router for Omega Mandate.

const HOST_NAME = "com.omega.mandate.host";
const ALLOWED_OPS = new Set([
  "status",
  "lock",
  "autofill_lookup",
  "totp_code",
  "passkey_assert"
]);

const rt = typeof browser !== "undefined" ? browser.runtime : chrome.runtime;

function isStrictHttpsOrigin(origin) {
  if (typeof origin !== "string" || !origin.startsWith("https://")) {
    return false;
  }
  try {
    const parsed = new URL(origin);
    return parsed.protocol === "https:" && parsed.origin === origin;
  } catch {
    return false;
  }
}

function sendNative(payload) {
  return new Promise((resolve) => {
    try {
      rt.sendNativeMessage(HOST_NAME, payload, (reply) => {
        if (rt.lastError) {
          resolve({ ok: false, err: "native_host_unavailable" });
          return;
        }
        resolve(reply || { ok: false, err: "empty_reply" });
      });
    } catch {
      resolve({ ok: false, err: "native_host_error" });
    }
  });
}

rt.onMessage.addListener((msg, sender, sendResponse) => {
  if (!msg || typeof msg !== "object" || !ALLOWED_OPS.has(msg.op)) {
    sendResponse({ ok: false, err: "unsupported_op" });
    return false;
  }
  if (msg.op !== "status" && msg.op !== "lock") {
    if (!sender || sender.frameId !== 0 || typeof sender.url !== "string") {
      sendResponse({ ok: false, err: "origin_mismatch" });
      return false;
    }
    let tabOrigin = "";
    try {
      tabOrigin = new URL(sender.url).origin;
    } catch {
      sendResponse({ ok: false, err: "origin_mismatch" });
      return false;
    }
    if (!isStrictHttpsOrigin(tabOrigin) || msg.origin !== tabOrigin) {
      sendResponse({ ok: false, err: "origin_mismatch" });
      return false;
    }
  }
  sendNative(msg).then(sendResponse);
  return true;
});
