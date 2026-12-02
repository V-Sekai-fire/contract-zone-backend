"use client";

import { useEffect } from "react";
import { useSearchParams } from "next/navigation";

import { restoreReturnIntent } from "~/hooks/return-intent/common";

import { getOAuth2State } from "./state";

// Static export: the OAuth2 CSRF-state nonce is read client-side from ?state=. It was a server
// searchParams read, which forced the page dynamic and failed `output: export`.
export function OAuth2StateRestore() {
	const nonce = useSearchParams().get("state");

	useEffect(() => {
		if (!nonce) return;

		const { ri } = getOAuth2State(nonce) || {};
		restoreReturnIntent(ri || "/");
	}, [nonce]);

	return null;
}
