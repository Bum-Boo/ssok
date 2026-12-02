// Share-link endpoint: https://<project>.supabase.co/functions/v1/robot?c=K7Q-29M
//
// Browsers are redirected (302) to the web build with ?r=<code>; link-preview crawlers
// (Discord, X, Slack, KakaoTalk, ...) receive an Open Graph page with the title, nickname
// and thumbnail. Deploy with --no-verify-jwt: crawlers send no Authorization header.
//
// Supabase rewrites text/html responses to text/plain on the shared *.supabase.co domain
// (see supabase/README.md). Redirects work there; rich previews need a custom domain or
// another HTML host in front of this function.
import { appLink, codeFromUrl, isCrawler, renderPage, type SharedRobot } from "./page.ts";

const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const config = {
	appUrl: Deno.env.get("SSOK_APP_URL") ?? "https://bum-boo.github.io/ssok/",
	supabaseUrl,
	bucket: "robot-thumbnails",
};

async function findRobot(code: string): Promise<SharedRobot | null> {
	if (!code || !supabaseUrl || !anonKey) {
		return null;
	}
	const query = new URLSearchParams({
		select: "title,nickname,share_code,thumbnail_path",
		share_code: `eq.${code}`,
		limit: "1",
	});
	// The anon key reads through row-level security, so hidden robots stay hidden.
	const response = await fetch(`${supabaseUrl}/rest/v1/robots?${query}`, {
		headers: { apikey: anonKey, Authorization: `Bearer ${anonKey}`, Accept: "application/json" },
	});
	if (!response.ok) {
		return null;
	}
	const rows = await response.json();
	return Array.isArray(rows) && rows.length === 1 ? rows[0] as SharedRobot : null;
}

Deno.serve(async (request: Request): Promise<Response> => {
	if (request.method !== "GET" && request.method !== "HEAD") {
		return new Response(null, { status: 405, headers: { Allow: "GET, HEAD" } });
	}
	const url = new URL(request.url);
	const code = codeFromUrl(url);
	if (!isCrawler(request.headers.get("user-agent"))) {
		// The app validates the code itself and asks before loading anything.
		return new Response(null, {
			status: 302,
			headers: { Location: appLink(config.appUrl, code), "Cache-Control": "no-store" },
		});
	}
	let robot: SharedRobot | null = null;
	try {
		robot = await findRobot(code);
	} catch (_error) {
		robot = null;
	}
	const body = renderPage(config, robot, code);
	return new Response(request.method === "HEAD" ? null : body, {
		status: robot || !code ? 200 : 404,
		headers: {
			"Content-Type": "text/html; charset=utf-8",
			"Cache-Control": "public, max-age=300",
			"X-Content-Type-Options": "nosniff",
		},
	});
});
