"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import { redirect } from "next/dist/client/components/redirect";

import { logout as _logout } from "~/api";
import { getOptionalSession } from "~/data/session";
import { getQueryClient } from "~/query";

import { useReturnIntent } from "./return-intent";

export const useOptionalSession = () => {
	const queryClient = useQueryClient();

	// Static export: a plain query (not suspense) so the session fetch runs on the client after
	// hydration, never during prerender (which would hit the network at build time).
	const { data: session } = useQuery({
		queryFn: async () => {
			const data = await getOptionalSession();
			if (!data) return null;

			queryClient.setQueryData(["users", data.user.username], data.user);
			return data;
		},
		queryKey: ["session"],
		refetchOnWindowFocus: "always"
	});

	// Email verification is handled by the OIDC provider — no in-app confirm-email gate.
	return session;
};

export const useSession = () => {
	const { withReturnIntent } = useReturnIntent();
	const session = useOptionalSession();

	// Only redirect once the query has settled to "no session" — undefined means still loading
	// (and during prerender it is always undefined, so no redirect fires at build time).
	if (session === null) redirect(withReturnIntent("/login").href);

	return session;
};

export async function logout() {
	getQueryClient().setQueryData(["session"], null);
	await _logout().catch(() => {});
}
