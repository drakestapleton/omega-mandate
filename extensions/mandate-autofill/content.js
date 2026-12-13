// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright 2026 M. Drake Stapleton (Omega Mandate — Private Evaluation)
// Zero-tracker explicit-action exact-origin content script (top frame HTTPS only).

(() => {
  if (window.top !== window.self || window.location.protocol !== "https:") {
    return;
  }
  const rt = typeof browser !== "undefined" ? browser.runtime : chrome.runtime;
  const exactOrigin = window.location.origin;

  function requestAutofill() {
    return new Promise((resolve) => {
      rt.sendMessage({ op: "autofill_lookup", origin: exactOrigin }, (reply) => {
        if (!reply || !reply.ok || reply.origin !== exactOrigin) {
          resolve(false);
          return;
        }
        const pwInput = document.querySelector('input[type="password"]');
        if (!pwInput) {
          resolve(false);
          return;
        }
        const userInput = document.querySelector(
          'input[type="email"], input[type="text"][autocomplete="username"], input[name*="user"]'
        );
        if (userInput && typeof reply.username === "string") {
          userInput.value = reply.username;
          userInput.dispatchEvent(new Event("input", { bubbles: true }));
        }
        if (typeof reply.password === "string") {
          pwInput.value = reply.password;
          pwInput.dispatchEvent(new Event("input", { bubbles: true }));
          resolve(true);
          return;
        }
        resolve(false);
      });
    });
  }

  function requestTotp() {
    return new Promise((resolve) => {
      rt.sendMessage({ op: "totp_code", origin: exactOrigin }, (reply) => {
        if (!reply || !reply.ok || reply.origin !== exactOrigin) {
          resolve(null);
          return;
        }
        resolve(reply.code || null);
      });
    });
  }

  function requestPasskeyAssert(rpId, challenge) {
    return new Promise((resolve) => {
      rt.sendMessage(
        { op: "passkey_assert", origin: exactOrigin, rpId, challenge },
        (reply) => {
          if (!reply || !reply.ok || reply.origin !== exactOrigin || reply.rpId !== rpId) {
            resolve(null);
            return;
          }
          resolve(reply);
        }
      );
    });
  }

  // Trigger only on explicit Alt+Shift+M owner gesture (never passive page scraping).
  window.addEventListener("keydown", (ev) => {
    if (ev.altKey && ev.shiftKey && ev.code === "KeyM") {
      ev.preventDefault();
      requestAutofill();
    }
  });

  // Expose read-only test hook only inside extension isolated world.
  globalThis.__mandateAutofillBridge = Object.freeze({
    requestAutofill,
    requestTotp,
    requestPasskeyAssert
  });
})();
