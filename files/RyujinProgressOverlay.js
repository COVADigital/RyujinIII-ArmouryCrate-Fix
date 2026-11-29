/* Ryujin III upload-progress overlay (local WORKAROUND, not ASUS code).
 * While Armoury Crate's loading mask shows a "NN%" label, read the real transfer
 * progress from the local shim (http://127.0.0.1:1044/progress, which follows the
 * AIOFanSDK log) and show it in that label. It touches only that one text node and
 * restores the original value afterwards. If the shim isn't running, it does nothing.
 * Remove with Uninstall-RyujinFix.ps1. */
(function () {
  'use strict';
  var URL = 'http://127.0.0.1:1044/progress';
  var PCT = /^\s*\d{1,3}\s*%\s*$/;
  var touched = null, original = null, delay = 1500;

  function maskTextNode() {
    var masks = document.querySelectorAll('[class*="appMask--"][class*="show--"]');
    for (var i = 0; i < masks.length; i++) {
      var el = masks[i].querySelector('[class*="appMaskContentText--"]');
      if (!el) continue;
      for (var n = el.firstChild; n; n = n.nextSibling) {
        if (n.nodeType === 3 && (n === touched || PCT.test(n.nodeValue))) return n;
      }
    }
    return null;
  }
  function restore() {
    if (touched && original !== null && touched.isConnected) touched.nodeValue = original;
    touched = null; original = null;
  }
  function tick() {
    var node = maskTextNode();
    if (!node) { restore(); delay = 1500; return setTimeout(tick, delay); }
    fetch(URL, { cache: 'no-store' })
      .then(function (r) { return r.json(); })
      .then(function (p) {
        if (p && p.active && typeof p.pct === 'number') {
          if (touched !== node) { restore(); touched = node; original = node.nodeValue; }
          var v = Math.max(0, Math.min(100, Math.round(p.pct))) + '%';
          if (node.nodeValue !== v) node.nodeValue = v;
          delay = 400;
        } else { restore(); delay = 800; }
      })
      .catch(function () { restore(); delay = 4000; })
      .then(function () { setTimeout(tick, delay); });
  }
  setTimeout(tick, 1500);
})();
