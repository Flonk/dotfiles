// ==UserScript==
// @name         youtube ad skipper
// @match        *://*.youtube.com/*
// @run-at       document-start
// ==/UserScript==

(() => {
  const css = `
    ytd-ad-slot-renderer, ytd-in-feed-ad-layout-renderer, ytd-banner-promo-renderer,
    ytd-promoted-sparkles-web-renderer, ytd-player-legacy-desktop-watch-ads-renderer,
    ytd-engagement-panel-section-list-renderer[target-id="engagement-panel-ads"],
    #masthead-ad, #player-ads, .ytp-ad-overlay-container, ytd-statement-banner-renderer,
    ytd-rich-item-renderer:has(ytd-ad-slot-renderer), ytd-merch-shelf-renderer
    { display: none !important; }`;
  const addStyle = () => {
    if (document.getElementById("qb-yt-ads")) return;
    const s = document.createElement("style");
    s.id = "qb-yt-ads";
    s.textContent = css;
    (document.head || document.documentElement).appendChild(s);
  };
  const tick = () => {
    addStyle();
    const player = document.querySelector(".html5-video-player");
    if (!player || !player.classList.contains("ad-showing")) return;
    const skip = document.querySelector(".ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern");
    if (skip) skip.click();
    const v = player.querySelector("video");
    if (v && isFinite(v.duration)) {
      v.muted = true;
      v.currentTime = v.duration;
    }
  };
  new MutationObserver(tick).observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ["class"] });
  setInterval(tick, 500);
})();
