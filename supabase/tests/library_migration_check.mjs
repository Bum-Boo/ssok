// Applies the robot library migration to an in-process PostgreSQL (PGlite) with stub
// auth/storage schemas and checks limits, row-level security and counters.
//
// Usage (from the repository root; PGlite is a dev-only dependency, not in the app):
//   npm install --prefix <dir> @electric-sql/pglite@0.2.17
//   node supabase/tests/library_migration_check.mjs <dir>/node_modules/@electric-sql/pglite/dist/index.js
//
// This does not replace a run against real Supabase (`supabase db reset`): PGlite has no
// PostgREST, GoTrue or Storage API. It checks the SQL the migration installs.
import { readFileSync } from "node:fs";
import { fileURLToPath, pathToFileURL } from "node:url";
import { dirname, join, resolve } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const modulePath = process.argv[2];
if (!modulePath) {
	console.error("pass the path to @electric-sql/pglite/dist/index.js");
	process.exit(2);
}
const { PGlite } = await import(pathToFileURL(resolve(modulePath)).href);

let checks = 0;
let failures = 0;
function check(condition, label) {
	checks += 1;
	if (!condition) {
		failures += 1;
		console.error("FAIL " + label);
	}
}

const db = new PGlite();
await db.exec(readFileSync(join(here, "stub_platform.sql"), "utf8"));
const migration = readFileSync(join(here, "..", "migrations", "20261202000000_robot_library.sql"), "utf8");
try {
	await db.exec(migration);
	check(true, "migration applies");
} catch (error) {
	console.error(error);
	check(false, "migration applies: " + error.message);
	process.exit(1);
}

const users = {
	a: "00000000-0000-4000-8000-00000000000a",
	b: "00000000-0000-4000-8000-00000000000b",
	c: "00000000-0000-4000-8000-00000000000c",
	d: "00000000-0000-4000-8000-00000000000d",
};
for (const id of Object.values(users)) {
	await db.query("insert into auth.users (id) values ($1)", [id]);
}

async function as(role, uid) {
	await db.exec("reset role");
	await db.query("select set_config('request.jwt.claim.sub', $1, false)", [uid ?? ""]);
	if (role !== "postgres") {
		await db.exec(`set role ${role}`);
	}
}

async function attempt(sql, params = []) {
	try {
		const result = await db.query(sql, params);
		return { rows: result.rows, affected: result.affectedRows ?? 0 };
	} catch (error) {
		return { error: error.message };
	}
}

function project(overrides = {}) {
	return {
		format: "ssok-project",
		version: 1,
		title: "Line follower",
		graph: {
			version: 1,
			parts: [{ id: "kit_wheel_40", transform: [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0] }],
			links: [],
		},
		source: "motor.forward()\n",
		saved_utc: "2026-12-02T00:00:00",
		...overrides,
	};
}

async function upload(fields = {}) {
	const row = {
		title: "My racer",
		nickname: "robo",
		project: project(),
		auto_tags: ["wheeled"],
		user_tags: ["race"],
		thumbnail_path: null,
		parent_id: null,
		...fields,
	};
	return attempt(
		`insert into public.robots (title, nickname, project, auto_tags, user_tags, thumbnail_path, parent_id, like_count, hidden)
		 values ($1, $2, $3::jsonb, $4, $5, $6, $7, $8, $9) returning *`,
		[row.title, row.nickname, JSON.stringify(row.project), row.auto_tags, row.user_tags,
			row.thumbnail_path, row.parent_id, row.like_count ?? 99, row.hidden ?? true],
	);
}

// Anonymous visitors read but cannot write.
await as("anon");
check((await upload()).error !== undefined, "anon cannot upload");

// A signed-in user uploads; the server owns id, code, counters and visibility.
await as("authenticated", users.a);
const first = await upload({ thumbnail_path: `${users.a}/thumb_0001.webp` });
check(!first.error, "owner upload succeeds " + (first.error ?? ""));
const robot = first.rows?.[0] ?? {};
check(/^[2-9A-HJ-NP-Z]{3}-[2-9A-HJ-NP-Z]{3}$/.test(robot.share_code ?? ""), "share code format " + robot.share_code);
check(robot.owner_id === users.a, "owner forced to auth.uid()");
check(robot.like_count === 0 && robot.hidden === false, "client cannot preset counters or visibility");
check(JSON.stringify(robot.tags) === JSON.stringify(["wheeled", "race"]), "combined tag column");

const rejected = async (fields, code, label) => {
	const result = await upload(fields);
	check(result.error !== undefined && (code === null || result.error.includes(code)), label + " -> " + (result.error ?? "accepted"));
};
await rejected({ title: "x".repeat(41) }, "ssok_title_invalid", "title over 40 characters rejected");
await rejected({ title: "   " }, "ssok_title_invalid", "blank title rejected");
await rejected({ nickname: "n".repeat(21) }, "ssok_nickname_invalid", "nickname over 20 characters rejected");
await rejected({ title: "f u-c k bot" }, "ssok_banned_word", "spaced banned word rejected");
await rejected({ nickname: "씨 발" }, "ssok_banned_word", "Korean banned word rejected");
await rejected({ title: "call 010-1234-5678" }, "ssok_personal_info", "phone number rejected");
await rejected({ nickname: "me@example.com" }, "ssok_personal_info", "e-mail rejected");
await rejected({ project: { ...project(), extra: 1 } }, "ssok_project_invalid", "extra project key rejected");
await rejected({ project: project({ version: 2 }) }, "ssok_project_invalid", "project version 2 rejected");
await rejected({ project: project({ format: "ssok-stage" }) }, "ssok_project_invalid", "wrong format rejected");
await rejected({ project: project({ graph: { version: 1, parts: [], links: [] } }) }, "ssok_project_invalid", "empty robot rejected");
await rejected({ project: project({ graph: { version: 1, parts: [{ id: "../x", transform: [] }], links: [] } }) }, "ssok_project_invalid", "bad part id rejected");
await rejected({ project: project({ source: "a".repeat(65537) }) }, "ssok_source_too_large", "64 KB source limit");
await rejected({ project: project({ source: "a".repeat(60000), title: "big", saved_utc: "x".repeat(10) , graph: { version: 1, parts: Array.from({ length: 256 }, () => ({ id: "kit_beam_60", transform: Array(12).fill(1234567.123456789) })), links: Array.from({ length: 1024 }, () => ({ a_part: 0, a_port: "p".repeat(300), b_part: 1, b_port: "q".repeat(300) })) } }) }, "ssok_project_too_large", "512 KB project limit");
await rejected({ user_tags: [] }, null, "at least one user tag");
await rejected({ user_tags: ["race", "carry", "dance", "art"] }, null, "at most three user tags");
await rejected({ user_tags: ["anything"] }, null, "free-text user tag rejected");
await rejected({ auto_tags: ["rocket"] }, null, "unknown auto tag rejected");
await rejected({ thumbnail_path: `${users.b}/thumb_0001.webp` }, "ssok_thumbnail_invalid", "thumbnail outside own folder rejected");
await rejected({ thumbnail_path: `${users.a}/../x.png` }, "ssok_thumbnail_invalid", "thumbnail traversal rejected");

// Robots are immutable for users.
check((await attempt("update public.robots set like_count = 500 where id = $1", [robot.id])).error !== undefined, "owner cannot update counters");

// Remix lineage.
await as("authenticated", users.b);
const remix = await upload({ title: "Faster racer", parent_id: robot.id });
check(!remix.error && remix.rows[0].parent_id === robot.id, "remix keeps parent_id");

// Likes: one per user, counted by trigger.
check(!(await attempt("insert into public.robot_likes (robot_id) values ($1)", [robot.id])).error, "like succeeds");
check((await attempt("insert into public.robot_likes (robot_id) values ($1)", [robot.id])).error !== undefined, "second like rejected");
await as("anon");
let visible = await attempt("select like_count from public.robots where id = $1", [robot.id]);
check(visible.rows?.[0]?.like_count === 1, "like count visible to everyone");
await as("authenticated", users.c);
check((await attempt("delete from public.robot_likes where robot_id = $1", [robot.id])).affected === 0, "cannot remove another user's like");
await as("authenticated", users.b);
check((await attempt("delete from public.robot_likes where robot_id = $1 and user_id = $2", [robot.id, users.b])).affected === 1, "unlike succeeds");
visible = await attempt("select like_count from public.robots where id = $1", [robot.id]);
check(visible.rows?.[0]?.like_count === 0, "unlike decrements");

// Ownership of deletes.
check((await attempt("delete from public.robots where id = $1", [robot.id])).affected === 0, "cannot delete another user's robot");

// Reports: one per user; auto-hide at the threshold (default 3).
for (const uid of [users.b, users.c]) {
	await as("authenticated", uid);
	check(!(await attempt("insert into public.robot_reports (robot_id, reason) values ($1, 'spam')", [robot.id])).error, "report accepted");
}
await as("authenticated", users.c);
check((await attempt("insert into public.robot_reports (robot_id) values ($1)", [robot.id])).error !== undefined, "duplicate report rejected");
await as("anon");
check((await attempt("select id from public.robots where id = $1", [robot.id])).rows.length === 1, "still visible below threshold");
await as("authenticated", users.d);
check(!(await attempt("insert into public.robot_reports (robot_id) values ($1)", [robot.id])).error, "third report accepted");
await as("anon");
check((await attempt("select id from public.robots where id = $1", [robot.id])).rows.length === 0, "hidden at threshold for the public");
await as("authenticated", users.a);
check((await attempt("select hidden from public.robots where id = $1", [robot.id])).rows[0]?.hidden === true, "owner still sees the hidden robot");
await as("authenticated", users.b);
check((await attempt("insert into public.robot_likes (robot_id) values ($1)", [robot.id])).error !== undefined, "hidden robot cannot be liked");

// Settings and word list are not exposed.
await as("anon");
check((await attempt("select * from public.banned_words")).rows?.length === 0, "word list not readable");
check((await attempt("select * from public.library_settings")).rows?.length === 0, "settings not readable");
check((await attempt("select public.library_new_share_code()")).error !== undefined, "internal helpers not callable");

// Daily upload limit (lowered for the test).
await as("postgres");
await db.exec("update public.library_settings set value = 3 where key = 'daily_upload_limit'");
await as("authenticated", users.c);
const outcomes = [];
for (let index = 0; index < 4; index += 1) {
	outcomes.push(await upload({ title: "Daily " + index }));
}
check(outcomes.slice(0, 3).every((item) => !item.error), "uploads below the daily limit succeed");
check((outcomes[3].error ?? "").includes("ssok_daily_limit"), "daily limit enforced -> " + (outcomes[3].error ?? "accepted"));

// Thumbnail storage policy.
await as("authenticated", users.a);
check(!(await attempt("insert into storage.objects (bucket_id, name) values ('robot-thumbnails', $1)", [`${users.a}/thumb_0002.webp`])).error, "owner uploads into own folder");
check((await attempt("insert into storage.objects (bucket_id, name) values ('robot-thumbnails', $1)", [`${users.b}/thumb_0002.webp`])).error !== undefined, "cannot upload into another folder");
const bucket = await attempt("select public, file_size_limit, allowed_mime_types from storage.buckets where id = 'robot-thumbnails'");
check(bucket.rows?.[0]?.public === true && Number(bucket.rows[0].file_size_limit) === 262144, "public thumbnail bucket with size limit");

// Owner deletes; remixes keep living with a cleared parent.
check((await attempt("delete from public.robots where id = $1", [robot.id])).affected === 1, "owner deletes own robot");
await as("anon");
const orphan = await attempt("select parent_id from public.robots where id = $1", [remix.rows[0].id]);
check(orphan.rows?.[0] && orphan.rows[0].parent_id === null, "remix parent cleared after delete");

console.log(`library_migration_check: ${checks} checks, ${failures} failures`);
process.exit(failures ? 1 : 0);
