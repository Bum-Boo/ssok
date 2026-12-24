// Checks the share-card page helpers:  node share/test/page_check.mjs
import {
	appLink,
	codeFromUrl,
	escapeHtml,
	isCrawler,
	normalizeCode,
	renderPage,
	thumbnailUrl,
} from "../lib/page.mjs";

let checks = 0;
let failures = 0;
function check(condition, label) {
	checks += 1;
	if (!condition) {
		failures += 1;
		console.error("FAIL " + label);
	}
}

check(normalizeCode("k7q 29m") === "K7Q-29M", "lower case and spaces normalized");
check(normalizeCode("K7Q29M") === "K7Q-29M", "dash inserted");
check(normalizeCode("K7Q-29O") === "", "letter O rejected");
check(normalizeCode("K7Q-291") === "", "digit 1 rejected");
check(normalizeCode("K7Q-2I0") === "", "I and 0 rejected");
check(normalizeCode("K7Q-29") === "", "short code rejected");
check(normalizeCode(null) === "", "missing code rejected");

const base = "https://ssok-share.example/r";
check(codeFromUrl(new URL(base + "?c=k7q-29m")) === "K7Q-29M", "code from ?c");
check(codeFromUrl(new URL(base + "/K7Q-29M")) === "K7Q-29M", "code from path");
check(codeFromUrl(new URL(base)) === "", "link root has no code");
check(codeFromUrl(new URL("https://ssok-share.example/api/robot")) === "", "function path has no code");
check(codeFromUrl(new URL(base + "/%E0%A4")) === "", "broken escapes rejected");

check(isCrawler("Mozilla/5.0 (compatible; Discordbot/2.0; +https://discordapp.com)"), "Discord crawler");
check(isCrawler("Twitterbot/1.0"), "X crawler");
check(!isCrawler("Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/131.0"), "browser is not a crawler");

check(appLink("https://bum-boo.github.io/ssok/", "K7Q-29M") === "https://bum-boo.github.io/ssok/?r=K7Q-29M", "app deep link");

const config = { appUrl: "https://bum-boo.github.io/ssok/", supabaseUrl: "https://example.supabase.co/", bucket: "robot-thumbnails" };
const owner = "00000000-0000-4000-8000-00000000000a";
check(thumbnailUrl(config, `${owner}/thumb_0001.webp`) === `https://example.supabase.co/storage/v1/object/public/robot-thumbnails/${owner}/thumb_0001.webp`, "public thumbnail URL");
check(thumbnailUrl(config, "../../secret.png") === "", "thumbnail traversal rejected");

const robot = { title: "<Racer> & \"Co\"", nickname: "robo's", share_code: "K7Q-29M", thumbnail_path: `${owner}/thumb_0001.webp` };
const page = renderPage(config, robot, "K7Q-29M");
check(page.includes(`<meta property="og:title" content="${escapeHtml("<Racer> & \"Co\" · ssok")}">`), "escaped title meta");
check(!page.includes("<Racer>"), "no raw markup from user text");
check(page.includes('property="og:image"') && page.includes("summary_large_image"), "thumbnail card");
check(page.includes("robo&#39;s"), "nickname in description");
check(page.includes('http-equiv="refresh"') && page.includes("?r=K7Q-29M"), "browser fallback redirect");
const missing = renderPage(config, null, "K7Q-29M");
check(!missing.includes("og:image") && missing.includes("No shared robot"), "unknown code page");

console.log(`share_page_check: ${checks} checks, ${failures} failures`);
process.exit(failures ? 1 : 0);
