// Pure helpers for the share-card page. No platform APIs, so the same module runs in the
// Vercel function and in `node share/test/page_check.mjs`.

export const ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

/** Accepts "k7q 29m", "K7Q-29M" or "K7Q29M"; returns "K7Q-29M" or "" when invalid. */
export function normalizeCode(input) {
	const compact = String(input ?? "").toUpperCase().replace(/[\s-]/g, "");
	if (compact.length !== 6) {
		return "";
	}
	for (const character of compact) {
		if (!ALPHABET.includes(character)) {
			return "";
		}
	}
	return compact.slice(0, 3) + "-" + compact.slice(3);
}

/** Code from `?c=`, `?r=` or the last path segment (`/r/K7Q-29M`). */
export function codeFromUrl(url) {
	const query = url.searchParams.get("c") ?? url.searchParams.get("r");
	if (query) {
		return normalizeCode(query);
	}
	const segments = url.pathname.split("/").filter((segment) => segment.length > 0);
	const last = segments[segments.length - 1] ?? "";
	if (["robot", "r", "api"].includes(last.toLowerCase())) {
		return "";
	}
	try {
		return normalizeCode(decodeURIComponent(last));
	} catch {
		return "";
	}
}

const CRAWLERS = /discordbot|twitterbot|slackbot|facebookexternalhit|facebot|telegrambot|whatsapp|linkedinbot|embedly|kakaotalk-scrap|skypeuripreview|redditbot|applebot|googlebot|bingbot|mastodon|pinterest|vkshare|line-poker|yeti|daum/i;

export function isCrawler(userAgent) {
	return CRAWLERS.test(String(userAgent ?? ""));
}

/** The web build reads `r` on boot and offers to load the robot as a copy. */
export function appLink(appUrl, code) {
	const target = new URL(appUrl);
	if (code) {
		target.searchParams.set("r", code);
	}
	return target.toString();
}

export function thumbnailUrl(config, path) {
	if (!path || !/^[0-9a-f-]{36}\/[A-Za-z0-9_-]{8,64}\.(png|webp)$/.test(path)) {
		return "";
	}
	return `${config.supabaseUrl.replace(/\/+$/, "")}/storage/v1/object/public/${config.bucket}/${path}`;
}

export function escapeHtml(value) {
	return String(value)
		.replace(/&/g, "&amp;")
		.replace(/</g, "&lt;")
		.replace(/>/g, "&gt;")
		.replace(/"/g, "&quot;")
		.replace(/'/g, "&#39;");
}

/** Query that reads one visible robot through row-level security with the publishable key. */
export function robotQuery(config, code) {
	const query = new URLSearchParams({
		select: "title,nickname,share_code,thumbnail_path",
		share_code: `eq.${code}`,
		limit: "1",
	});
	return {
		url: `${config.supabaseUrl.replace(/\/+$/, "")}/rest/v1/robots?${query}`,
		headers: { apikey: config.publishableKey, Accept: "application/json" },
	};
}

/** Open Graph / Twitter card page. Browsers that do receive HTML are sent on to the app. */
export function renderPage(config, robot, code) {
	const target = appLink(config.appUrl, robot ? robot.share_code : "");
	const title = robot ? `${robot.title} · ssok` : "ssok robot library";
	const description = robot
		? `A robot by ${robot.nickname} in the ssok workshop. Code ${robot.share_code} — open it, then press Run.`
		: code
			? `No shared robot uses the code ${code}. Build your own in the ssok workshop.`
			: "Build, wire and program a robot in the ssok workshop.";
	const image = robot ? thumbnailUrl(config, robot.thumbnail_path) : "";
	const meta = [
		`<meta property="og:type" content="website">`,
		`<meta property="og:site_name" content="ssok">`,
		`<meta property="og:title" content="${escapeHtml(title)}">`,
		`<meta property="og:description" content="${escapeHtml(description)}">`,
		`<meta property="og:url" content="${escapeHtml(target)}">`,
		`<meta name="twitter:title" content="${escapeHtml(title)}">`,
		`<meta name="twitter:description" content="${escapeHtml(description)}">`,
		`<meta name="theme-color" content="#171c24">`,
	];
	if (image) {
		meta.push(
			`<meta property="og:image" content="${escapeHtml(image)}">`,
			`<meta property="og:image:width" content="480">`,
			`<meta property="og:image:height" content="270">`,
			`<meta name="twitter:card" content="summary_large_image">`,
			`<meta name="twitter:image" content="${escapeHtml(image)}">`,
		);
	} else {
		meta.push(`<meta name="twitter:card" content="summary">`);
	}
	return [
		"<!doctype html>",
		'<html lang="en">',
		"<head>",
		'<meta charset="utf-8">',
		`<title>${escapeHtml(title)}</title>`,
		...meta,
		`<meta http-equiv="refresh" content="0; url=${escapeHtml(target)}">`,
		"</head>",
		"<body>",
		`<p><a href="${escapeHtml(target)}">${escapeHtml(title)}</a></p>`,
		"</body>",
		"</html>",
	].join("\n");
}
