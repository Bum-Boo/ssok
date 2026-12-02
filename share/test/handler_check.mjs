// Runs the Vercel handler locally: unit calls with a mocked Supabase, then a real local HTTP
// server on 127.0.0.1 (no deployment). With --live it also reads the configured Supabase
// project with the publishable key (read-only).
//   node share/test/handler_check.mjs [--live]
import http from "node:http";
import { settings as config, respond } from "../api/robot.js";

let checks = 0;
let failures = 0;
function check(condition, label) {
	checks += 1;
	if (!condition) {
		failures += 1;
		console.error("FAIL " + label);
	}
}

const owner = "00000000-0000-4000-8000-00000000000a";
const robot = { title: "Line racer", nickname: "robo", share_code: "K7Q-29M", thumbnail_path: `${owner}/abcdefgh12345678.webp` };
const requested = [];
const mockFetch = async (url, init) => {
	requested.push({ url, init });
	const rows = url.includes("share_code=eq.K7Q-29M") ? [robot] : [];
	return { ok: true, json: async () => rows };
};

function fakeResponse() {
	return {
		statusCode: 0, headers: {}, body: undefined,
		setHeader(name, value) { this.headers[name.toLowerCase()] = value; },
		end(body) { this.body = body; },
	};
}

const discord = "Mozilla/5.0 (compatible; Discordbot/2.0; +https://discordapp.com)";
const chrome = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36";

let res = fakeResponse();
await respond({ method: "GET", url: "/api/robot?c=k7q29m", headers: { "user-agent": chrome } }, res, config, mockFetch);
check(res.statusCode === 302 && res.headers.location === "https://bum-boo.github.io/ssok/?r=K7Q-29M", "browser redirected to the web build: " + res.headers.location);
check(requested.length === 0, "browsers do not cause a database read");

res = fakeResponse();
await respond({ method: "GET", url: "/api/robot?c=K7Q-29M", headers: { "user-agent": discord } }, res, config, mockFetch);
check(res.statusCode === 200 && res.headers["content-type"] === "text/html; charset=utf-8", "crawler gets text/html");
check(res.body.includes('property="og:title" content="Line racer · ssok"') && res.body.includes("og:image") && res.body.includes(robot.thumbnail_path), "card has title and thumbnail");
check(res.headers.vary === "User-Agent", "cache varies by user agent");
check(requested.length === 1 && requested[0].url.startsWith(config.supabaseUrl + "/rest/v1/robots?") && requested[0].init.headers.apikey === config.publishableKey, "reads Supabase REST with the publishable key");
check(!requested[0].url.includes("project"), "never downloads the project document");

res = fakeResponse();
await respond({ method: "GET", url: "/api/robot?c=ABC-234", headers: { "user-agent": discord } }, res, config, mockFetch);
check(res.statusCode === 404 && res.body.includes("No shared robot"), "unknown code page");

res = fakeResponse();
await respond({ method: "GET", url: "/api/robot?c=not-a-code", headers: { "user-agent": chrome } }, res, config, mockFetch);
check(res.statusCode === 302 && res.headers.location === "https://bum-boo.github.io/ssok/", "invalid code goes to the app home");

res = fakeResponse();
await respond({ method: "POST", url: "/api/robot", headers: {} }, res, config, mockFetch);
check(res.statusCode === 405, "only GET and HEAD");

res = fakeResponse();
await respond({ method: "HEAD", url: "/api/robot?c=K7Q-29M", headers: { "user-agent": discord } }, res, config, mockFetch);
check(res.statusCode === 200 && res.body === undefined, "HEAD has no body");

res = fakeResponse();
await respond({ method: "GET", url: "/api/robot?c=K7Q-29M", headers: { "user-agent": discord } }, res, config, async () => { throw new Error("offline"); });
check(res.statusCode === 404 && res.headers["content-type"].startsWith("text/html"), "Supabase failure still returns a page");

// A real local HTTP server around the same handler (as `vercel dev` would serve it).
const server = http.createServer((req, response) => respond(req, response, config, mockFetch));
await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
const port = server.address().port;
try {
	const card = await fetch(`http://127.0.0.1:${port}/api/robot?c=K7Q-29M`, { headers: { "user-agent": discord } });
	const text = await card.text();
	check(card.status === 200 && card.headers.get("content-type") === "text/html; charset=utf-8" && text.includes("twitter:card"), "served over HTTP as text/html");
	const visit = await fetch(`http://127.0.0.1:${port}/api/robot?c=K7Q-29M`, { headers: { "user-agent": chrome }, redirect: "manual" });
	check(visit.status === 302 && visit.headers.get("location").endsWith("?r=K7Q-29M"), "served redirect over HTTP");
} finally {
	await new Promise((resolve) => server.close(resolve));
}

if (process.argv.includes("--live")) {
	// Read-only: a code nobody has gets a real "no robot" answer from the project.
	res = fakeResponse();
	await respond({ method: "GET", url: "/api/robot?c=ZZZ-ZZZ", headers: { "user-agent": discord } }, res, config);
	check(res.statusCode === 404 && res.body.includes("No shared robot uses the code ZZZ-ZZZ"), "live Supabase read with the publishable key");
	const direct = await fetch(`${config.supabaseUrl}/rest/v1/robots?select=share_code&limit=1`, { headers: { apikey: config.publishableKey } });
	check(direct.ok, "live REST status " + direct.status);
}

console.log(`share handler_check: ${checks} checks, ${failures} failures`);
process.exit(failures ? 1 : 0);
