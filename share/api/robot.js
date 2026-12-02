// Share link: https://<deployment>/r/K7Q-29M (rewritten to /api/robot?c=K7Q-29M).
//
// Browsers get a 302 to the web build with ?r=<code>. Link-preview crawlers (Discord, X,
// Slack, KakaoTalk, ...) get an HTML page with Open Graph/Twitter meta: title, nickname and
// thumbnail. Supabase Edge Functions cannot serve text/html on *.supabase.co, which is why
// this runs on Vercel (ADR 0046). Only the public publishable key is used.
import { appLink, codeFromUrl, isCrawler, renderPage, robotQuery } from "../lib/page.mjs";

// Public values; deployments can override them with environment variables.
export const settings = {
	supabaseUrl: process.env.SUPABASE_URL || "https://eltoewnckjrdfqkqbgus.supabase.co",
	publishableKey: process.env.SUPABASE_PUBLISHABLE_KEY || "sb_publishable_EKHUnGZbsVsCYthS2eKF8g_xnedUizz",
	appUrl: process.env.SSOK_APP_URL || "https://bum-boo.github.io/ssok/",
	bucket: "robot-thumbnails",
};

export async function findRobot(target, code, fetcher = fetch) {
	if (!code) {
		return null;
	}
	const request = robotQuery(target, code);
	const response = await fetcher(request.url, { headers: request.headers });
	if (!response.ok) {
		return null;
	}
	const rows = await response.json();
	return Array.isArray(rows) && rows.length === 1 ? rows[0] : null;
}

/** Node.js (req, res) handler; `fetcher` and `settings` are replaceable in tests. */
export async function respond(req, res, target = settings, fetcher = fetch) {
	if (req.method !== "GET" && req.method !== "HEAD") {
		res.statusCode = 405;
		res.setHeader("Allow", "GET, HEAD");
		res.end();
		return;
	}
	const url = new URL(req.url, "https://share.invalid");
	const code = codeFromUrl(url);
	if (!isCrawler(req.headers["user-agent"])) {
		// The app validates the code itself and asks before loading anything.
		res.statusCode = 302;
		res.setHeader("Location", appLink(target.appUrl, code));
		res.setHeader("Cache-Control", "no-store");
		res.end();
		return;
	}
	let robot = null;
	try {
		robot = await findRobot(target, code, fetcher);
	} catch {
		robot = null;
	}
	const body = renderPage(target, robot, code);
	res.statusCode = robot || !code ? 200 : 404;
	res.setHeader("Content-Type", "text/html; charset=utf-8");
	res.setHeader("Cache-Control", "public, max-age=0, s-maxage=300");
	res.setHeader("Vary", "User-Agent");
	res.setHeader("X-Content-Type-Options", "nosniff");
	res.end(req.method === "HEAD" ? undefined : body);
}

export default function handler(req, res) {
	return respond(req, res);
}
