const {JSDOM} = require("jsdom");
const assert = require("node:assert/strict");
const scripts = JSON.parse(require("node:fs").readFileSync(process.argv[2], "utf8"));

async function check(service, url, forbidden, allowed, selector) {
  const dom = new JSDOM("<html><head></head><body></body></html>", {url,runScripts:"outside-only"});
  const w = dom.window;
  const d = w.document;
  let blocked = 0;
  w.webkit = {messageHandlers:{blocked:{postMessage:v=>{assert.equal(v,1);blocked++}}}};
  try {
    w.eval(scripts[service]);
    w.history.pushState({}, "", forbidden);
    assert.equal(w.location.href, url);
    w.history.replaceState({}, "", "/never-approved/route");
    assert.equal(w.location.href, url);
    const a = d.createElement("a");
    a.href = forbidden;
    d.body.appendChild(a);
    a.click();
    assert.equal(blocked, 3);
    w.history.replaceState({}, "", allowed);
    assert.equal(w.location.pathname, allowed);
    d.querySelector("style").remove();
    const card = d.createElement("div");
    card.innerHTML = selector;
    d.body.appendChild(card);
    await new Promise(r=>setTimeout(r,5));
    assert.ok(d.querySelector("style"));
    assert.equal(w.getComputedStyle(card.firstChild).display,"none");
    dom.reconfigure({url: new URL(forbidden,url).href});
    w.dispatchEvent(new w.Event("popstate"));
    assert.ok(d.documentElement.hasAttribute("data-cm-block"));
    assert.equal(blocked, 4);
    console.log(service,"SPA, click, DOM, history OK");
  } finally { w.close(); }
}
(async()=>{
  await check("Instagram","https://www.instagram.com/direct/inbox/","/reels/","/my.name/",'<a href="/reel/ABC"></a>');
  await check("YouTube","https://m.youtube.com/watch?v=123","/%73horts/abc","/feed/subscriptions",'<div id="related"></div>');
  await check("TikTok","https://www.tiktok.com/@my.name","/foryou","/tiktokstudio/upload",'<div data-e2e="recommend-list"></div>');
})().catch(e=>{console.error(e);process.exitCode=1});
