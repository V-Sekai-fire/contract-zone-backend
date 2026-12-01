function environment<T>(value: unknown, name: string): T {
	if (!value) throw new Error(`Missing environment variable: ${name}.`);
	return value as T;
}

export const development = process.env.NODE_ENV === "development";

if (development && typeof window === "undefined") {
	process.env["NODE_TLS_REJECT_UNAUTHORIZED"] = "0";
}

export const urls = {
	discord: "https://discord.gg/7BQDHesck8",
	github: "https://github.com/v-sekai",
	twitter: "https://twitter.com/vsekaiofficial"
};

interface serverEnvType {
	origin: string;
	apiOrigin: string;
	turnstileSiteKey: string
};

// Static export: all config is build-time `NEXT_PUBLIC_*`, inlined by `next build` and identical on
// server (build) and client. No runtime env injection (next-runtime-env is gone with the Node server).
// Keys MUST be referenced as string literals so Next can statically inline them.
let envCache: serverEnvType | null = null;

export const getServerEnv = (): serverEnvType | null => {
	if (envCache) return envCache;
	try {
		envCache = {
			origin: environment<string>(process.env.NEXT_PUBLIC_ORIGIN, "NEXT_PUBLIC_ORIGIN"),
			apiOrigin: environment<string>(process.env.NEXT_PUBLIC_API_ORIGIN, "NEXT_PUBLIC_API_ORIGIN"),
			turnstileSiteKey: environment<string>(process.env.NEXT_PUBLIC_TURNSTILE_SITEKEY, "NEXT_PUBLIC_TURNSTILE_SITEKEY"),
		};
		return envCache;
	} catch (error) {
		console.error("Error reading environment:", String(error));
	}
	return null;
};

/**
 * A set of first-party origins, these are given special treatment in the
 * application, such as in OAuth2 redirection & opening links in a new tab.
 * Add to set below if required.
 */
const firstPartyOrigins: Set<string> = new Set([]);

export const getFirstPartyOrigins = (): Set<string> => {
	const appOrigin = getServerEnv()?.origin;
	let origins = firstPartyOrigins;

	if (appOrigin) {
		origins.add(appOrigin);
	}

	return origins;
};
