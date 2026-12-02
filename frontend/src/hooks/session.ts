"use client";

import { useQueryClient, useSuspenseQuery } from "@tanstack/react-query";
import { redirect } from "next/dist/client/components/redirect";

import { logout as _logout } from "~/api";
import { getOptionalSession } from "~/data/session";
import { getQueryClient } from "~/query";

import { useReturnIntent } from "./return-intent";

export const useOptionalSession = () => {
	const queryClient = useQueryClient();

	const { data: session } = useSuspenseQuery({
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

	if (!session) redirect(withReturnIntent("/login").href);

	return session;
};

export async function logout() {
	getQueryClient().setQueryData(["session"], null);
	await _logout().catch(() => {});
}
