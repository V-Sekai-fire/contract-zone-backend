"use client";

import {
	loginWithProvider as _loginWithProvider,
	type ProviderID
} from "~/api";

import { setOAuth2State, type OAuth2State } from "./state";

// Static export: client-side OAuth2 kickoff. Ask the API for the provider's authorize URL + state nonce,
// stash the nonce client-side, then navigate. (Full client-side OIDC+PKCE is the Phase 3 gateway work.)
export async function loginWithProvider(
	providerId: ProviderID,
	state: Omit<OAuth2State, "p">
) {
	const { data } = await _loginWithProvider({
		path: { provider: providerId }
	});

	if (!data) return;

	setOAuth2State(data.state, { p: providerId, ...state });
	window.location.href = data.url;
}
