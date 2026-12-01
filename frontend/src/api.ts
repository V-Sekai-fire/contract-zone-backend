import { client } from "@hey-api/client-fetch";
import { randomInt } from "@ariesclark/extensions";

import { development, getServerEnv } from "./environment";

const config = client.getConfig();

config.baseUrl = getServerEnv()?.apiOrigin || "";
// Static export: the browser carries auth cookies itself (credentials: "include"). No server-side
// header forwarding — next/headers is gone with the Node server.
config.fetch = async (request: Request) => {
	if (development)
		// Simulate network latency in development, encouraging optimistic updates & proper loading states.
		await new Promise((resolve) =>
			setTimeout(
				resolve,
				// Random latency between 20ms and 200ms, doubled for non-GET requests.
				randomInt(20, 200) * (request.method.toUpperCase() === "GET" ? 1 : 2)
			)
		);

	return fetch(new Request(request, { credentials: "include" }));
};

export * from "./__generated/api";
export * as api from "./__generated/api";
