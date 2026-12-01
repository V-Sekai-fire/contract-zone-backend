import type { ProviderID } from "~/api";

export interface OAuth2State {
	p: ProviderID;
	ri: string;
}

// Static export: the OAuth2 CSRF-state nonce lives in sessionStorage (was an httpOnly cookie on the
// Node server). Scoped to the tab and cleared on completion; the gateway still validates the nonce.
function key(nonce: string) {
	return `oauth2.${nonce}`;
}

export function setOAuth2State(nonce: string, data: OAuth2State) {
	try {
		window.sessionStorage.setItem(key(nonce), JSON.stringify(data));
	} catch {
		// ignore (private mode / blocked storage)
	}
}

export function deleteOAuth2State(nonce: string) {
	try {
		window.sessionStorage.removeItem(key(nonce));
	} catch {
		// ignore
	}
}

export function getOAuth2State(nonce: string): OAuth2State | null {
	try {
		const data = window.sessionStorage.getItem(key(nonce));
		return data ? (JSON.parse(data) as OAuth2State) : null;
	} catch {
		return null;
	}
}
